import 'dart:typed_data';

import 'package:printing/printing.dart';

/// Shows a PDF with the phone's own print / "Save as PDF" / share window.
/// An interface, so tests can use a fake and never open the real window.
abstract class PdfShare {
  Future<void> show(Uint8List pdf, String fileName);
}

class PrintingPdfShare implements PdfShare {
  @override
  Future<void> show(Uint8List pdf, String fileName) async {
    await Printing.layoutPdf(onLayout: (_) async => pdf, name: fileName);
  }
}

/// The one used by the app. Tests replace it.
PdfShare pdfShare = PrintingPdfShare();
