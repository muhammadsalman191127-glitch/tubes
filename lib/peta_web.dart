import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

/// Peta Google tertanam (versi Chrome).
Widget petaTertanam(String url) => HtmlElementView.fromTagName(
      tagName: 'iframe',
      onElementCreated: (el) {
        final f = el as web.HTMLIFrameElement;
        f.src = url;
        f.style.border = '0';
      },
    );
