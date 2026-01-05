import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import '../models/quote_model.dart';
import '../services/pdf_service.dart';

class PdfPreviewScreen extends StatefulWidget {
  final QuoteModel quote;
  final PdfService pdfService;

  const PdfPreviewScreen({
    super.key,
    required this.quote,
    required this.pdfService,
  });

  @override
  State<PdfPreviewScreen> createState() => _PdfPreviewScreenState();
}

class _PdfPreviewScreenState extends State<PdfPreviewScreen> {
  double _zoomLevel = 1.0; // Will be calculated based on available space
  final double _minZoom = 0.25; // Allow zooming out to 25%
  final double _maxZoom = 5.0; // Allow zooming in to 500%
  final double _zoomStep = 0.25; // Zoom in/out by 25% each time
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  double _baseZoomLevel = 1.0; // Base zoom calculated from available space

  @override
  void initState() {
    super.initState();
    // Request focus when the screen loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _zoomIn() {
    setState(() {
      _zoomLevel = (_zoomLevel + _zoomStep).clamp(_minZoom, _maxZoom);
    });
  }

  void _zoomOut() {
    setState(() {
      _zoomLevel = (_zoomLevel - _zoomStep).clamp(_minZoom, _maxZoom);
    });
  }

  void _resetZoom() {
    setState(() {
      _zoomLevel = _baseZoomLevel; // Reset to calculated "fit to window" zoom
    });
  }

  double _calculateFitToWidthZoom(
    double availableWidth,
    double availableHeight,
  ) {
    // A4 dimensions in points (at 72 DPI)
    const double a4WidthPoints = 595.0; // 210mm
    const double a4HeightPoints = 842.0; // 297mm

    // Calculate scale to fit width - use 95% of available width to make PDF larger
    double widthScale = (availableWidth * 0.95) / a4WidthPoints;

    // Calculate scale to fit height - use 95% of available height
    double heightScale = (availableHeight * 0.95) / a4HeightPoints;

    // Use the smaller scale to ensure PDF fits entirely, but make it as large as possible
    double fitScale = widthScale < heightScale ? widthScale : heightScale;

    // Ensure the PDF is displayed at a good size - minimum 1.2x to make it noticeably larger
    // This will make the PDF fill most of the available space like in image 2
    return fitScale.clamp(1.2, 3.0);
  }

  bool _handleKeyEvent(KeyEvent event) {
    // Only handle key down events to avoid double triggering
    if (event is! KeyDownEvent) return false;

    // Check if Ctrl is pressed
    final isCtrlPressed = HardwareKeyboard.instance.isControlPressed;

    // Handle Ctrl + Plus/Minus for zoom
    if (isCtrlPressed) {
      if (event.logicalKey == LogicalKeyboardKey.equal ||
          event.logicalKey == LogicalKeyboardKey.add ||
          event.logicalKey == LogicalKeyboardKey.numpadAdd) {
        _zoomIn();
        return true;
      } else if (event.logicalKey == LogicalKeyboardKey.minus ||
          event.logicalKey == LogicalKeyboardKey.numpadSubtract) {
        _zoomOut();
        return true;
      } else if (event.logicalKey == LogicalKeyboardKey.digit0 ||
          event.logicalKey == LogicalKeyboardKey.numpad0) {
        _resetZoom();
        return true;
      }
    }

    return false;
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      // Check if Ctrl is pressed
      final isCtrlPressed = HardwareKeyboard.instance.isControlPressed;

      if (isCtrlPressed) {
        // Ctrl + Scroll = Zoom
        setState(() {
          if (event.scrollDelta.dy < 0) {
            // Scroll up = Zoom in
            _zoomLevel = (_zoomLevel + _zoomStep).clamp(_minZoom, _maxZoom);
          } else {
            // Scroll down = Zoom out
            _zoomLevel = (_zoomLevel - _zoomStep).clamp(_minZoom, _maxZoom);
          }
        });
      }
      // If Ctrl is not pressed, let the scroll event pass through normally
      // This allows normal scrolling of the PDF content
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${widget.quote.documentType == 'quote' ? 'Quote' : 'Invoice'} Preview - ${widget.quote.docNumber}',
        ),
        backgroundColor: Colors.black87,
        actions: [
          // Zoom controls in app bar
          IconButton(
            icon: const Icon(Icons.zoom_out),
            onPressed: _zoomLevel > _minZoom ? _zoomOut : null,
            tooltip: 'Zoom Out (Ctrl + -)',
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Text(
                '${(_zoomLevel * 100).toInt()}%',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.zoom_in),
            onPressed: _zoomLevel < _maxZoom ? _zoomIn : null,
            tooltip: 'Zoom In (Ctrl + +)',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _resetZoom,
            tooltip: 'Reset Zoom (Ctrl + 0)',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: KeyboardListener(
        focusNode: _focusNode,
        onKeyEvent: _handleKeyEvent,
        autofocus: true,
        child: Listener(
          onPointerSignal: _handlePointerSignal,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Calculate the base zoom level to fit the available space on first build
              if (_baseZoomLevel == 1.0 &&
                  constraints.maxWidth > 0 &&
                  constraints.maxHeight > 0) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) {
                    setState(() {
                      _baseZoomLevel = _calculateFitToWidthZoom(
                        constraints.maxWidth,
                        constraints.maxHeight,
                      );
                      if (_zoomLevel == 1.0) {
                        _zoomLevel = _baseZoomLevel;
                      }
                    });
                  }
                });
              }

              return Container(
                width: constraints.maxWidth,
                height: constraints.maxHeight,
                color: Colors.grey,
                child: Transform.scale(
                  scale: _zoomLevel,
                  alignment: Alignment.center,
                  child: PdfPreview(
                    build: (format) =>
                        widget.pdfService.generateDocument(widget.quote),
                    allowPrinting: true,
                    allowSharing: true,
                    canChangeOrientation: false,
                    canChangePageFormat: false,
                    canDebug: false,
                    pdfFileName:
                        '${widget.quote.documentType.replaceAll(' ', '_')}_${widget.quote.docNumber}.pdf',
                    scrollViewDecoration: const BoxDecoration(
                      color: Colors.grey,
                    ),
                    // Set page format to fit width - this ensures full page is visible
                    pageFormats: {'A4': PdfPageFormat.a4},
                    // Use fit width mode to show full page without horizontal scrolling
                    useActions: true,
                    // Set maxPageWidth to make PDF larger - use most of available width
                    maxPageWidth: constraints.maxWidth > 0
                        ? constraints.maxWidth * 0.85
                        : double.infinity,
                  ),
                ),
              );
            },
          ),
        ),
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // Floating zoom in button
          FloatingActionButton(
            heroTag: 'zoom_in',
            onPressed: _zoomLevel < _maxZoom ? _zoomIn : null,
            tooltip: 'Zoom In (Ctrl + +)',
            backgroundColor: _zoomLevel < _maxZoom
                ? Colors.black87
                : Colors.grey,
            child: const Icon(Icons.add),
          ),
          const SizedBox(height: 8),
          // Floating zoom out button
          FloatingActionButton(
            heroTag: 'zoom_out',
            onPressed: _zoomLevel > _minZoom ? _zoomOut : null,
            tooltip: 'Zoom Out (Ctrl + -)',
            backgroundColor: _zoomLevel > _minZoom
                ? Colors.black87
                : Colors.grey,
            child: const Icon(Icons.remove),
          ),
          const SizedBox(height: 8),
          // Floating reset zoom button
          FloatingActionButton(
            heroTag: 'reset_zoom',
            onPressed: _resetZoom,
            tooltip: 'Reset Zoom (Ctrl + 0)',
            backgroundColor: Colors.black87,
            child: const Icon(Icons.fit_screen),
          ),
        ],
      ),
    );
  }
}
