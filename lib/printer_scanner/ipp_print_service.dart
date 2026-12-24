import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

class IppPrintService {
  static const String defaultPrinterHost = '10.0.2.2';
  static const int defaultPrinterPort = 631;
  static const String printerPath = '/ipp/print';

  static const String expectedCertificateSha1 =
      '**********'; // Replace with the actual SHA-1 fingerprint of the printer's SSL certificate.

  static Future<bool> printImage({
    required Uint8List imageBytes,
    required String mimeType,
    String jobName = 'Aljazeera Print Test',
    int copies = 1,
    String paperSize = 'iso_a4_210x297mm',
    int orientation = 3,
  }) async {
    if (!['image/png', 'image/jpeg'].contains(mimeType)) {
      print('IPP error: Unsupported image MIME type: $mimeType');
      return false;
    }

    return _sendDocument(
      documentBytes: imageBytes,
      mimeType: mimeType,
      jobName: jobName,
      copies: copies,
      paperSize: paperSize,
      orientation: orientation,
    );
  }

  static Future<bool> printPdf({
    required Uint8List pdfBytes,
    String jobName = 'Aljazeera PDF Print',
    int copies = 1,
    String paperSize = 'iso_a4_210x297mm',
    int orientation = 3,
  }) async {
    if (pdfBytes.length < 5 ||
        ascii.decode(pdfBytes.sublist(0, 5), allowInvalid: true) != '%PDF-') {
      print('IPP error: Invalid or empty PDF.');
      return false;
    }

    return _sendDocument(
      documentBytes: pdfBytes,
      mimeType: 'application/pdf',
      jobName: jobName,
      copies: copies,
      paperSize: paperSize,
      orientation: orientation,
    );
  }

  static Future<bool> _sendDocument({
    required Uint8List documentBytes,
    required String mimeType,
    required String jobName,
    required int copies,
    required String paperSize,
    required int orientation,
  }) async {
    if (documentBytes.isEmpty ||
        copies < 1 ||
        copies > 99 ||
        ![
          'iso_a4_210x297mm',
          'iso_a5_148x210mm',
          'na_letter_8.5x11in',
        ].contains(paperSize) ||
        ![3, 4].contains(orientation)) {
      print('IPP error: Invalid document or print settings.');
      return false;
    }

    final prefs = await SharedPreferences.getInstance();
    final host = prefs.getString('saved_ipp_host') ?? defaultPrinterHost;
    final port = prefs.getInt('saved_ipp_port') ?? defaultPrinterPort;

    if (InternetAddress.tryParse(host) == null || port < 1 || port > 65535) {
      print('IPP error: Invalid server address or port.');
      return false;
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);

    client.badCertificateCallback = (cert, certificateHost, certificatePort) {
      final fingerprint = cert.sha1
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join()
          .toUpperCase();

      return certificateHost == host &&
          certificatePort == port &&
          fingerprint == expectedCertificateSha1;
    };

    try {
      final uri = Uri(
        scheme: 'https',
        host: host,
        port: port,
        path: printerPath,
      );

      print('IPP: Sending $mimeType to $uri');

      final request = await client.postUrl(uri);
      request.headers.contentType = ContentType('application', 'ipp');

      request.add(
        _buildPrintJobHeader(
          host: host,
          port: port,
          mimeType: mimeType,
          jobName: jobName,
          copies: copies,
          paperSize: paperSize,
          orientation: orientation,
        ),
      );

      request.add(documentBytes);

      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );

      final responseBytes = await response
          .fold<BytesBuilder>(
            BytesBuilder(),
            (builder, chunk) => builder..add(chunk),
          )
          .then((builder) => builder.takeBytes());

      print('IPP HTTP status: ${response.statusCode}');
      print('IPP response length: ${responseBytes.length}');

      if (response.statusCode != HttpStatus.ok || responseBytes.length < 8) {
        print('IPP error: Invalid HTTP response.');
        return false;
      }

      final status = (responseBytes[2] << 8) | responseBytes[3];
      print('IPP operation status: 0x${status.toRadixString(16)}');

      if (status <= 0x00ff) {
        print('IPP: Server accepted the print job.');
        return true;
      }

      print('IPP error response:');
      print(utf8.decode(responseBytes, allowMalformed: true));
      return false;
    } catch (error, stackTrace) {
      print('IPP exception: $error');
      print(stackTrace);
      return false;
    } finally {
      client.close(force: true);
    }
  }

  static Uint8List _buildPrintJobHeader({
    required String host,
    required int port,
    required String mimeType,
    required String jobName,
    required int copies,
    required String paperSize,
    required int orientation,
  }) {
    final bytes = BytesBuilder();

    // IPP 1.1, Print-Job, request-id 1.
    bytes.add([0x01, 0x01, 0x00, 0x02, 0x00, 0x00, 0x00, 0x01]);
    bytes.addByte(0x01);

    _addAttribute(bytes, 0x47, 'attributes-charset', 'utf-8');
    _addAttribute(bytes, 0x48, 'attributes-natural-language', 'en');
    _addAttribute(
      bytes,
      0x45,
      'printer-uri',
      'https://$host:$port$printerPath',
    );
    _addAttribute(bytes, 0x42, 'requesting-user-name', 'AljazeeraPrint');
    _addAttribute(bytes, 0x49, 'document-format', mimeType);

    bytes.addByte(0x02);
    _addAttribute(bytes, 0x42, 'job-name', jobName);
    _addAttribute(bytes, 0x44, 'media', paperSize);
    _addIntegerAttribute(bytes, 'copies', copies);
    _addIntegerAttribute(bytes, 'orientation-requested', orientation);

    bytes.addByte(0x03);
    return bytes.takeBytes();
  }

  static void _addAttribute(
    BytesBuilder output,
    int valueTag,
    String name,
    String value,
  ) {
    final nameBytes = utf8.encode(name);
    final valueBytes = utf8.encode(value);

    output.addByte(valueTag);
    _addShort(output, nameBytes.length);
    output.add(nameBytes);
    _addShort(output, valueBytes.length);
    output.add(valueBytes);
  }

  static void _addIntegerAttribute(
    BytesBuilder output,
    String name,
    int value,
  ) {
    final nameBytes = utf8.encode(name);

    output.addByte(0x21);
    _addShort(output, nameBytes.length);
    output.add(nameBytes);
    _addShort(output, 4);
    output.add([
      (value >> 24) & 0xff,
      (value >> 16) & 0xff,
      (value >> 8) & 0xff,
      value & 0xff,
    ]);
  }

  static void _addShort(BytesBuilder output, int value) {
    output.add([(value >> 8) & 0xff, value & 0xff]);
  }
}
