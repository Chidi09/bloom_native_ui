import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';

/// Run with: flutter run -t lib/documents_catalog.dart
Future<void> main() async {
  await BloomNativeUi.initialize();
  runApp(BloomNativeUi.wrap(const DocumentsCatalogApp()));
}

class DocumentsCatalogApp extends StatefulWidget {
  const DocumentsCatalogApp({super.key});

  @override
  State<DocumentsCatalogApp> createState() => _DocumentsCatalogAppState();
}

class _DocumentsCatalogAppState extends State<DocumentsCatalogApp> {
  Uri? _pdfURL;
  int _page = 0;
  int _pageCount = 0;
  double? _scale;
  String _status = 'Preparing a local two-page PDF…';
  Uint8List _drawing = Uint8List(0);
  BloomNativePencilCommand? _command;
  int _commandRevision = 0;
  bool _scanPresented = false;
  Directory? _temporaryDirectory;

  @override
  void initState() {
    super.initState();
    _writeDemoPDF();
  }

  @override
  void dispose() {
    final url = _pdfURL;
    final directory = _temporaryDirectory;
    if (url != null && directory != null) {
      unawaited(directory
          .delete(recursive: true)
          .then<void>((_) {})
          .catchError((Object _) {}));
    }
    super.dispose();
  }

  Future<void> _writeDemoPDF() async {
    final directory = await Directory.systemTemp.createTemp('bloom-documents-');
    final file = File('${directory.path}/two-pages.pdf');
    await file.writeAsBytes(_minimalPDF(), flush: true);
    if (!mounted) {
      await directory.delete(recursive: true);
      return;
    }
    setState(() {
      _temporaryDirectory = directory;
      _pdfURL = file.uri;
      _status = 'PDFKit loaded from a local temporary file.';
    });
  }

  Uint8List _minimalPDF() {
    const objects = <String>[
      '<< /Type /Catalog /Pages 2 0 R >>',
      '<< /Type /Pages /Kids [3 0 R 6 0 R] /Count 2 >>',
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
          '/Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>',
      '<< /Length 48 >>\nstream\nBT /F1 28 Tf 72 700 Td (Bloom PDF page 1) Tj ET\nendstream',
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
          '/Resources << /Font << /F1 5 0 R >> >> /Contents 7 0 R >>',
      '<< /Length 48 >>\nstream\nBT /F1 28 Tf 72 700 Td (Bloom PDF page 2) Tj ET\nendstream',
    ];
    final output = StringBuffer('%PDF-1.4\n');
    final offsets = <int>[0];
    for (var i = 0; i < objects.length; i++) {
      offsets.add(latin1.encode(output.toString()).length);
      output.write('${i + 1} 0 obj\n${objects[i]}\nendobj\n');
    }
    final xrefOffset = latin1.encode(output.toString()).length;
    output.write('xref\n0 ${objects.length + 1}\n');
    output.write('0000000000 65535 f \n');
    for (final offset in offsets.skip(1)) {
      output.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
    }
    output.write('trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n');
    output.write('startxref\n$xrefOffset\n%%EOF\n');
    return Uint8List.fromList(latin1.encode(output.toString()));
  }

  void _runCommand(BloomNativePencilCommand command) {
    setState(() {
      _command = command;
      _commandRevision++;
    });
  }

  @override
  Widget build(BuildContext context) => WidgetsApp(
        color: const Color(0xff2878d0),
        builder: (context, _) => BloomNativeView(
          height: MediaQuery.sizeOf(context).height,
          child: BloomNativeNavigation(
            title: 'Documents',
            child: BloomNativeList(children: [
              BloomNativeSection(
                title: 'PDFKit · $_status',
                footer: _pageCount == 0
                    ? 'Waiting for PDFKit…'
                    : 'Page ${_page + 1} of $_pageCount'
                        '${_scale == null ? '' : ' · ${_scale!.toStringAsFixed(2)}×'}',
                children: [
                  if (_pdfURL == null)
                    BloomNativeProgress(label: 'Creating PDF')
                  else
                    BloomNativePDFView(
                      key: 'pdf-viewer',
                      fileURL: _pdfURL!,
                      page: _page,
                      onPageChanged: (value) {
                        if (mounted) setState(() => _page = value);
                      },
                      onPageCountChanged: (value) {
                        if (mounted) setState(() => _pageCount = value);
                      },
                      onScaleChanged: (value) {
                        if (mounted) setState(() => _scale = value);
                      },
                      onError: (error) {
                        if (mounted) setState(() => _status = error.message);
                      },
                    ).frame(height: 320),
                ],
              ),
              BloomNativeSection(
                title: 'PencilKit',
                footer:
                    'Finger drawing is enabled. The canvas remains editable '
                    'and callbacks keep the serialized PKDrawing in Dart state.',
                children: [
                  BloomNativePencilCanvas(
                    key: 'pencil-canvas',
                    drawingData: _drawing,
                    allowsFingerDrawing: true,
                    showsToolPicker: true,
                    command: _command,
                    commandRevision: _commandRevision,
                    onDrawingChanged: (value) {
                      if (mounted) setState(() => _drawing = value);
                    },
                    onError: (error) {
                      if (mounted) setState(() => _status = error.message);
                    },
                  ).frame(height: 300),
                  BloomNativeRow(children: [
                    BloomNativeButton(
                      label: 'Undo',
                      onPressed: () =>
                          _runCommand(BloomNativePencilCommand.undo),
                    ),
                    BloomNativeButton(
                      label: 'Redo',
                      onPressed: () =>
                          _runCommand(BloomNativePencilCommand.redo),
                    ),
                    BloomNativeButton(
                      label: 'Clear',
                      onPressed: () =>
                          _runCommand(BloomNativePencilCommand.clear),
                    ),
                  ]),
                ],
              ),
              BloomNativeSection(
                title: 'VisionKit document camera',
                footer: 'Simulator support varies. It may show the camera '
                    'permission prompt but cannot capture pages. Use a device '
                    'and add NSCameraUsageDescription.',
                children: [
                  BloomNativeButton(
                    label: 'Scan pages',
                    icon: 'doc.viewfinder',
                    onPressed: () {
                      if (mounted) setState(() => _scanPresented = true);
                    },
                  ),
                  BloomNativeDocumentScanner(
                    key: 'document-scanner',
                    presented: _scanPresented,
                    content: BloomNativeText('Ready to scan'),
                    onScanned: (pages) {
                      if (!mounted) return;
                      setState(() {
                        _scanPresented = false;
                        _status = 'Scanned ${pages.length} page(s): '
                            '${pages.first.path}; copy files before app exit.';
                      });
                    },
                    onCancelled: () {
                      if (mounted) setState(() => _scanPresented = false);
                    },
                    onPresentedChanged: (value) {
                      if (mounted) setState(() => _scanPresented = value);
                    },
                    onError: (error) {
                      if (mounted) {
                        setState(() {
                          _scanPresented = false;
                          _status = '${error.code}: ${error.message}';
                        });
                      }
                    },
                  ),
                ],
              ),
            ]),
          ),
        ),
      );
}
