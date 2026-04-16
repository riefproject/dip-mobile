import '../opencv_models.dart';

class VisionHistoryManager {
  final List<ProcessingHistoryEntry> entries = [];
  int currentIndex = -1;

  bool get canUndo => currentIndex > 0;
  bool get canRedo => currentIndex >= 0 && currentIndex < entries.length - 1;
  ProcessingHistoryEntry? get currentEntry =>
      currentIndex >= 0 && currentIndex < entries.length
      ? entries[currentIndex]
      : null;

  void add(ProcessingHistoryEntry entry) {
    if (currentIndex < entries.length - 1) {
      entries.removeRange(currentIndex + 1, entries.length);
    }

    entries.add(entry);
    if (entries.length > 10) {
      entries.removeAt(0);
    }
    currentIndex = entries.length - 1;
  }

  ProcessingHistoryEntry? undo() {
    if (!canUndo) {
      return null;
    }
    currentIndex--;
    return currentEntry;
  }

  ProcessingHistoryEntry? redo() {
    if (!canRedo) {
      return null;
    }
    currentIndex++;
    return currentEntry;
  }

  void clear() {
    entries.clear();
    currentIndex = -1;
  }
}
