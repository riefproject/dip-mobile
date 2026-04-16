import 'dart:typed_data';

enum ImageTarget { original, reference }

class ProcessingSection {
  final String title;
  final String description;
  final Uint8List? imageBytes;
  final String? text;

  const ProcessingSection({
    required this.title,
    required this.description,
    this.imageBytes,
    this.text,
  });

  bool get hasImage => imageBytes != null;
}

class ProcessingReport {
  final List<ProcessingSection> sections;

  const ProcessingReport(this.sections);
}

class ProcessingHistoryEntry {
  final DateTime createdAt;
  final Uint8List thumbnailBytes;
  final Uint8List fullImageBytes;
  final ProcessingReport report;
  final String title;
  final int totalSections;

  const ProcessingHistoryEntry({
    required this.createdAt,
    required this.thumbnailBytes,
    required this.fullImageBytes,
    required this.report,
    required this.title,
    required this.totalSections,
  });
}
