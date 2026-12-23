import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';

/// Paints [page] (laid out at [size] logical pixels) into a PNG without
/// showing it on screen. Used to print journal pages that look exactly like
/// the app. With [shrink], [size] is the most it may take and the picture is
/// as small as the page.
Future<Uint8List> renderWidgetToPng(Widget page, {required Size size, double pixelRatio = 3, bool shrink = false}) async {
  final view = WidgetsBinding.instance.platformDispatcher.views.first;

  // Takes the page apart again: its animations would otherwise tick for as
  // long as the app is open.
  late VoidCallback close;

  RenderRepaintBoundary paintOnce() {
    final boundary = RenderRepaintBoundary();
    final renderView = RenderView(
      view: view,
      child: RenderPositionedBox(alignment: Alignment.topLeft, child: boundary),
      configuration: ViewConfiguration(logicalConstraints: BoxConstraints.tight(size), devicePixelRatio: 1),
    );
    final pipeline = PipelineOwner()..rootNode = renderView;
    renderView.prepareInitialFrame();
    final buildOwner = BuildOwner(focusManager: FocusManager());
    final root = RenderObjectToWidgetAdapter<RenderBox>(
      container: boundary,
      child: MediaQuery(
        data: MediaQueryData(size: size, devicePixelRatio: pixelRatio, disableAnimations: true),
        child: shrink ? ConstrainedBox(constraints: BoxConstraints.loose(size), child: page) : SizedBox.fromSize(size: size, child: page),
      ),
    ).attachToRenderTree(buildOwner);
    buildOwner
      ..buildScope(root)
      ..finalizeTree();
    pipeline
      ..flushLayout()
      ..flushCompositingBits()
      ..flushPaint();
    close = () {
      buildOwner.buildScope(root, () => RenderObjectToWidgetAdapter<RenderBox>(container: boundary).attachToRenderTree(buildOwner, root));
      buildOwner.finalizeTree();
    };
    return boundary;
  }

  // First pass asks google_fonts for the handwriting fonts; wait for them so
  // the second pass prints in the journal's own hand.
  paintOnce();
  close();
  try {
    await GoogleFonts.pendingFonts().timeout(const Duration(seconds: 8));
  } catch (_) {
    // offline and not cached yet: print with the fallback font
  }
  final boundary = paintOnce();
  final ui.Image image;
  try {
    image = await boundary.toImage(pixelRatio: pixelRatio);
  } finally {
    close();
  }
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}
