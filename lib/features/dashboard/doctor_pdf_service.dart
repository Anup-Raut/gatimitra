import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/models/user_profile.dart';
import '../../core/services/wellness_scorer_service.dart';
import '../../core/widgets/gatimitra_brand.dart';

/// Generates and prints/downloads a crisp 1-page Doctor Summary PDF.
///
/// SAFEGUARD: All text is strictly English (ASCII/Latin) so the default `pdf`
/// Helvetica font never throws Unicode errors regardless of the app's UI locale.
abstract final class DoctorPdfService {
  static Future<void> exportAndPrint({
    required UserProfile profile,
    required WellnessScoreSummary summary,
    required Map<String, dynamic> baselineMap,
    required Map<String, dynamic> latestMap,
    required int totalSessions,
  }) async {
    final doc = pw.Document();
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final tierColor = switch (summary.tier) {
      'Baseline Steady' => PdfColor.fromHex('#0E5A2B'),
      'Watch Trend' => PdfColor.fromHex('#7A4500'),
      _ => PdfColor.fromHex('#9C1F1A'),
    };
    final tierBg = switch (summary.tier) {
      'Baseline Steady' => PdfColor.fromHex('#E3F5E8'),
      'Watch Trend' => PdfColor.fromHex('#FFF3DC'),
      _ => PdfColor.fromHex('#FDECEA'),
    };

    String fmt(dynamic v, String unit, {int decimals = 2}) {
      if (v is! num) return '-';
      final numStr = decimals == 0
          ? v.round().toString()
          : v.toStringAsFixed(decimals);
      return unit.isEmpty ? numStr : '$numStr $unit';
    }

    final comparisonRows = <List<String>>[
      [
        'Gait Speed',
        fmt(baselineMap['gait_speed_mps'], 'm/s'),
        fmt(latestMap['gait_speed_mps'], 'm/s'),
      ],
      [
        'Cadence',
        fmt(baselineMap['cadence_spm'], 'spm', decimals: 0),
        fmt(latestMap['cadence_spm'], 'spm', decimals: 0),
      ],
      [
        'Step Symmetry',
        fmt(baselineMap['symmetry_pct'], '%', decimals: 1),
        fmt(latestMap['symmetry_pct'], '%', decimals: 1),
      ],
      [
        'Stride Variability (CV)',
        fmt(baselineMap['stride_cv_pct'], '%', decimals: 1),
        fmt(latestMap['stride_cv_pct'], '%', decimals: 1),
      ],
      [
        'Median Reaction Time',
        fmt(baselineMap['reaction_ms'], 'ms', decimals: 0),
        fmt(latestMap['reaction_ms'], 'ms', decimals: 0),
      ],
      [
        'Max Digit Span',
        fmt(baselineMap['digit_span_max'], 'digits', decimals: 0),
        fmt(latestMap['digit_span_max'], 'digits', decimals: 0),
      ],
      [
        'Dual-Task Cost',
        fmt(baselineMap['dual_task_cost_pct'], '%', decimals: 1),
        fmt(latestMap['dual_task_cost_pct'], '%', decimals: 1),
      ],
    ];

    pw.MemoryImage? lockupImage;
    try {
      final byteData = await rootBundle.load(GatiMitraLockup.assetPath);
      lockupImage = pw.MemoryImage(byteData.buffer.asUint8List());
    } catch (_) {
      lockupImage = null;
    }

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // Header (clean light surface so dark pine/charcoal brand lockup stays crisp)
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#F5F6F3'),
                  borderRadius: pw.BorderRadius.circular(10),
                  border: pw.Border.all(
                    color: PdfColor.fromHex('#2A4E46'),
                    width: 1.0,
                  ),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        if (lockupImage != null)
                          pw.Image(
                            lockupImage,
                            height: 28,
                            fit: pw.BoxFit.contain,
                          )
                        else
                          pw.Text(
                            'GatiMitra',
                            style: pw.TextStyle(
                              fontSize: 24,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColor.fromHex('#2A4E46'),
                            ),
                          ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          'Mobility & Cognitive Wellness Index - Doctor Summary',
                          style: pw.TextStyle(
                            fontSize: 10.5,
                            color: PdfColor.fromHex('#1C2321'),
                          ),
                        ),
                      ],
                    ),
                    pw.Text(
                      'Date: $dateStr',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromHex('#2A4E46'),
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 18),

              // Patient metadata
              pw.Container(
                padding: const pw.EdgeInsets.all(14),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColor.fromHex('#D2C8BA')),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          profile.fullName,
                          style: pw.TextStyle(
                            fontSize: 16,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          'Age: ${profile.age} yrs   |   Height: ${profile.heightCm.round()} cm   |   Role: ${profile.role}',
                          style: const pw.TextStyle(fontSize: 11),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'Total recorded wellness sessions: $totalSessions',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      ],
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: pw.BoxDecoration(
                        color: tierBg,
                        borderRadius: pw.BorderRadius.circular(8),
                        border: pw.Border.all(color: tierColor),
                      ),
                      child: pw.Column(
                        children: [
                          pw.Text(
                            '${summary.score} / 100',
                            style: pw.TextStyle(
                              fontSize: 20,
                              fontWeight: pw.FontWeight.bold,
                              color: tierColor,
                            ),
                          ),
                          pw.Text(
                            summary.tier,
                            style: pw.TextStyle(
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                              color: tierColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 18),

              // Baseline vs Latest table
              pw.Text(
                'Baseline vs Latest Numeric Comparison',
                style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColor.fromHex('#0F5C5C'),
                ),
              ),
              pw.SizedBox(height: 8),
              pw.TableHelper.fromTextArray(
                headerDecoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#D9EFEF'),
                ),
                headerStyle: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                ),
                cellStyle: const pw.TextStyle(fontSize: 11),
                cellPadding: const pw.EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                border: pw.TableBorder.all(
                  color: PdfColor.fromHex('#D2C8BA'),
                  width: 0.7,
                ),
                headers: ['Metric', 'Earliest Baseline', 'Latest'],
                data: comparisonRows,
              ),
              pw.SizedBox(height: 18),

              // Top 3 explainable contributing factors
              pw.Text(
                'Top Contributing Factors (Explainable Model)',
                style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColor.fromHex('#0F5C5C'),
                ),
              ),
              pw.SizedBox(height: 8),
              if (summary.factors.isEmpty)
                pw.Text(
                  'No numeric metrics recorded yet.',
                  style: const pw.TextStyle(fontSize: 11),
                )
              else
                for (final factor in summary.factors)
                  pw.Container(
                    margin: const pw.EdgeInsets.only(bottom: 6),
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromHex('#FAF6F0'),
                      borderRadius: pw.BorderRadius.circular(6),
                      border: pw.Border.all(color: PdfColor.fromHex('#D2C8BA')),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          factor.deltaText,
                          style: pw.TextStyle(
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.Text(
                          factor.isPositive ? 'Supportive' : 'Watch',
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: factor.isPositive
                                ? PdfColor.fromHex('#0E5A2B')
                                : PdfColor.fromHex('#7A4500'),
                          ),
                        ),
                      ],
                    ),
                  ),

              pw.Spacer(),
              pw.Divider(color: PdfColor.fromHex('#D2C8BA')),
              pw.SizedBox(height: 6),
              pw.Text(
                'Wellness tracking summary only - not a medical diagnosis. '
                'Please review with a registered medical practitioner.',
                style: const pw.TextStyle(
                  fontSize: 10,
                  color: PdfColors.grey700,
                ),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'Privacy note: Raw camera video is never stored or uploaded. '
                'Model: ${summary.modelVersion}',
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey600,
                ),
                textAlign: pw.TextAlign.center,
              ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      name: 'GatiMitra_Summary_${profile.firstName}_$dateStr.pdf',
      onLayout: (format) async => doc.save(),
    );
  }
}
