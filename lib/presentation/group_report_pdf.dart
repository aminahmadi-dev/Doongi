import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../application/state.dart';
import '../localization/strings.dart';
import 'common.dart';

Future<Uint8List> buildGroupReportPdf(
  List<GroupSnapshot> groups,
  Strings strings,
) async {
  if (groups.isEmpty) throw ArgumentError('Select at least one group.');
  final report = _ReportLayout(strings);
  for (final group in groups) {
    await report.addGroup(group);
  }
  return report.finish();
}

const _pageWidth = 595;
const _pageHeight = 842;
const _resolution = 2;
const _margin = 36.0;
const _pageBodyBottom = _pageHeight - 66.0;
const _brand = Color(0xff00776b);
const _ink = Color(0xff192526);
const _muted = Color(0xff4a5c5e);
const _rule = Color(0xffdde7e6);

class _ReportLayout {
  _ReportLayout(this.strings);

  final Strings strings;
  final _ImagePdf _pdf = _ImagePdf();
  late ui.PictureRecorder _recorder;
  late Canvas _canvas;
  late double _top;
  late String _groupName;
  int _page = 0;

  double get _bodyWidth => _pageWidth - 2 * _margin;
  TextDirection get _direction =>
      strings.isPersian ? TextDirection.rtl : TextDirection.ltr;

  TextPainter _text(
    String value,
    double width, {
    double size = 11,
    Color color = _ink,
    bool bold = false,
    int maxLines = 3,
    TextAlign align = TextAlign.start,
  }) => TextPainter(
    text: TextSpan(
      text: value,
      style: TextStyle(
        color: color,
        fontSize: size,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        fontFamilyFallback: const ['Noto Sans Arabic', 'Geeza Pro', 'Tahoma'],
        height: 1.35,
      ),
    ),
    textDirection: _direction,
    textAlign: align,
    locale: strings.locale,
    maxLines: maxLines,
    ellipsis: '…',
  )..layout(minWidth: width, maxWidth: width);

  void _line(double y) => _canvas.drawLine(
    Offset(_margin, y),
    Offset(_pageWidth - _margin, y),
    Paint()..color = _rule,
  );

  void _startPage() {
    _page++;
    _recorder = ui.PictureRecorder();
    _canvas = Canvas(_recorder)..scale(_resolution.toDouble());
    _canvas.drawColor(const Color(0xffffffff), ui.BlendMode.src);
    final brand = _text(
      '${strings('app')}  ·  ${strings('exportReport')}',
      _bodyWidth,
      color: _brand,
      bold: true,
    );
    brand.paint(_canvas, const Offset(_margin, _margin));
    final group = _text(_groupName, _bodyWidth, size: 24, bold: true);
    group.paint(_canvas, Offset(_margin, _margin + brand.height + 10));
    _top = _margin + brand.height + group.height + 24;
    brand.dispose();
    group.dispose();
    _line(_top - 8);
  }

  Future<void> _finishPage() async {
    _line(_pageHeight - 50);
    final page = _text(
      "${strings('pdfPage')} ${strings.number(_page)}",
      _bodyWidth,
      size: 10,
      color: _muted,
      align: TextAlign.end,
    );
    page.paint(_canvas, Offset(_margin, _pageHeight - 40));
    page.dispose();
    final picture = _recorder.endRecording();
    try {
      final image = await picture.toImage(
        _pageWidth * _resolution,
        _pageHeight * _resolution,
      );
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (data == null) throw StateError('Could not render the PDF page.');
        _pdf.addPage(data);
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }

  Future<void> _ensureSpace(double height) async {
    if (_top + height <= _pageBodyBottom) return;
    await _finishPage();
    _startPage();
  }

  Future<void> _section(String title) async {
    await _ensureSpace(174);
    final text = _text(title, _bodyWidth, size: 13, bold: true, color: _brand);
    text.paint(_canvas, Offset(_margin, _top + 15));
    _top += text.height + 23;
    text.dispose();
  }

  Future<void> _row(String title, {String? detail, String? total}) async {
    const valueWidth = 142.0;
    const gap = 12.0;
    final titleWidth = total == null
        ? _bodyWidth
        : _bodyWidth - valueWidth - gap;
    final label = _text(title, titleWidth, bold: total != null);
    final note = detail == null
        ? null
        : _text(detail, titleWidth, size: 10, color: _muted, maxLines: 5);
    final value = total == null
        ? null
        : _text(total, valueWidth, bold: true, align: TextAlign.end);
    final labelHeight = label.height + (note == null ? 0 : note.height + 3);
    final height = math.max(labelHeight, value?.height ?? 0.0) + 14;
    try {
      await _ensureSpace(height);
      final textX = strings.isPersian
          ? _pageWidth - _margin - titleWidth
          : _margin;
      label.paint(_canvas, Offset(textX, _top + 4));
      note?.paint(_canvas, Offset(textX, _top + label.height + 7));
      if (value != null) {
        final valueX = strings.isPersian
            ? _margin
            : _pageWidth - _margin - valueWidth;
        value.paint(_canvas, Offset(valueX, _top + 4));
      }
      _top += height;
      _line(_top);
    } finally {
      label.dispose();
      note?.dispose();
      value?.dispose();
    }
  }

  Future<void> addGroup(GroupSnapshot group) async {
    _groupName = group.data['name'] as String;
    _startPage();
    await _row(strings('total'), total: strings.money(group.total));

    await _section(strings('expenses'));
    if (group.expenses.isEmpty) await _row(strings('emptyExpenses'));
    for (final expense in group.expenses) {
      final payer = personName(strings, group, expense['payer'] as int);
      await _row(
        expense['title'] as String,
        detail:
            '${strings.date(expense['created'] as int)}  ·  '
            '${strings('payer')}: $payer  ·  ${strings(expense['method'] as String)}',
        total: strings.money(expense['amount'] as int),
      );
    }

    await _section(strings('balances'));
    for (final entry in group.balances.entries) {
      await _row(
        personName(strings, group, entry.key),
        detail: strings(
          entry.value > 0
              ? 'creditor'
              : entry.value < 0
              ? 'debtor'
              : 'settledBalance',
        ),
        total: strings.money(entry.value.abs()),
      );
    }

    await _section(strings('history'));
    if (group.settlements.isEmpty) await _row(strings('emptyHistory'));
    for (final settlement in group.settlements) {
      final sender = personName(strings, group, settlement['sender'] as int);
      final recipient = personName(
        strings,
        group,
        settlement['recipient'] as int,
      );
      await _row(
        strings.date(settlement['created'] as int),
        detail:
            "${strings('settlementSender')}: $sender\n"
            "${strings('settlementRecipient')}: $recipient",
        total: strings.money(settlement['amount'] as int),
      );
    }
    await _finishPage();
  }

  Uint8List finish() => _pdf.finish();
}

/// Stores Flutter-rendered pages as compressed RGB images so the document
/// preserves the shaper's joins and bidirectional text on any PDF viewer.
class _ImagePdf {
  final _bytes = BytesBuilder(copy: false)
    ..add(ascii.encode('%PDF-1.4\n'))
    ..add(const [37, 226, 227, 207, 211, 10]);
  final _offsets = <int, int>{};
  final _pages = <int>[];

  void _write(String text) => _bytes.add(ascii.encode(text));

  void _object(int id, String value, [List<int>? stream]) {
    _offsets[id] = _bytes.length;
    _write('$id 0 obj\n$value');
    if (stream != null) {
      _write('\nstream\n');
      _bytes.add(stream);
      _write('\nendstream');
    }
    _write('\nendobj\n');
  }

  void addPage(ByteData raster) {
    final rgba = raster.buffer.asUint8List(
      raster.offsetInBytes,
      raster.lengthInBytes,
    );
    final rgb = Uint8List(rgba.length ~/ 4 * 3);
    for (var i = 0, j = 0; i < rgba.length; i += 4, j += 3) {
      rgb[j] = rgba[i];
      rgb[j + 1] = rgba[i + 1];
      rgb[j + 2] = rgba[i + 2];
    }
    final pixels = zlib.encode(rgb);
    final page = _pages.length * 3 + 3;
    final image = page + 1;
    final content = page + 2;
    _pages.add(page);
    _object(
      page,
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $_pageWidth $_pageHeight] '
      '/Resources << /XObject << /Im0 $image 0 R >> >> /Contents $content 0 R >>',
    );
    _object(
      image,
      '<< /Type /XObject /Subtype /Image /Width ${_pageWidth * _resolution} '
      '/Height ${_pageHeight * _resolution} /ColorSpace /DeviceRGB '
      '/BitsPerComponent 8 /Filter /FlateDecode /Length ${pixels.length} >>',
      pixels,
    );
    final draw = ascii.encode(
      'q\n$_pageWidth 0 0 $_pageHeight 0 0 cm\n/Im0 Do\nQ\n',
    );
    _object(content, '<< /Length ${draw.length} >>', draw);
  }

  Uint8List finish() {
    _object(1, '<< /Type /Catalog /Pages 2 0 R >>');
    final children = _pages.map((id) => '$id 0 R').join(' ');
    _object(2, '<< /Type /Pages /Kids [$children] /Count ${_pages.length} >>');
    final xref = _bytes.length;
    final size = _offsets.length + 1;
    _write('xref\n0 $size\n0000000000 65535 f \n');
    for (var id = 1; id < size; id++) {
      _write('${_offsets[id].toString().padLeft(10, '0')} 00000 n \n');
    }
    _write('trailer\n<< /Size $size /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n');
    return _bytes.takeBytes();
  }
}
