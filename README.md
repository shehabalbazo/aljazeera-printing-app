# Aljazeera Printing – Smart Mobile Printing Application

Aljazeera Printing is a Flutter-based mobile printing application designed to simplify document and photo printing through network-connected printers. The application allows users to send PDF documents and images to an IPP-compatible printing server directly from their mobile devices.

The application provides multiple printing options, document previews, printer connection management, and printing history through a multilingual interface supporting Arabic and English.

## Features

### Printer Connection and Management

- Connect to network printers using IP addresses.
- Scan the local network to discover available devices.
- Configure printer IP addresses and connection ports.
- Test network connectivity before printing.
- Save printer connection settings for future use.
- Communicate with IPP-compatible printing servers over HTTPS.

### Document and Image Printing

- Print PDF documents.
- Print PNG and JPEG images.
- Configure the number of copies.
- Select supported paper sizes.
- Configure page orientation.
- Preview documents and images before printing.

### ID and Passport Photo Printing

- Select photos from the device gallery.
- Crop images using a predefined 3.5 × 4.5 aspect ratio.
- Generate multiple photo layouts.
- Preview different grid arrangements before printing.
- Print multiple ID photos on a single page.

### File Sharing and Import

- Receive PDF documents and images from other Android applications.
- Support Android Share Intent for single and multiple files.
- Preview shared files before printing.
- Display file names and file sizes.
- Process multiple shared files sequentially.

### Print History and Queue Management

- Maintain a history of previous printing tasks.
- Track printing job statuses.
- Manage pending and active printing tasks.
- Display accepted and failed printing requests.
- Store printing history locally using SharedPreferences.

### Multilingual Interface

- Arabic and English language support.
- Localized application interface and messages.
- Persistent language preferences.

## Technologies Used

| Technology | Purpose |
|---|---|
| Flutter | Cross-platform mobile application development |
| Dart | Application programming language |
| IPP (Internet Printing Protocol) | Printer communication and job submission |

## Printing Architecture

The application communicates with an IPP-compatible server over HTTPS. Documents and images are submitted as IPP Print-Job requests, allowing the server to process incoming printing tasks.

The current development environment uses a Windows-based IPP printing server for testing and an Android Emulator for mobile application testing.

The architecture is designed to support future integration with real network printers that provide IPP compatibility.

## Project Goal

Aljazeera Printing aims to provide a simple and practical mobile printing solution by combining network printer communication, document management, image processing, and file sharing into a single application.

The project also focuses on exploring the Internet Printing Protocol (IPP) and developing a foundation for compatibility with real network-connected printers.

## Support

If you like this project, consider giving it a ⭐ on GitHub.
