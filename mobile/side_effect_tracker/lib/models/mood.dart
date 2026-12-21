/// One mood choice: an emoji and a short word for screen readers.
class Mood {
  const Mood(this.emoji, this.label);

  final String emoji;
  final String label;
}

/// From worst (0) to best (4). The saved value is the position in this list.
const List<Mood> moods = [
  Mood('😞', 'Very bad'),
  Mood('😕', 'Bad'),
  Mood('😐', 'Okay'),
  Mood('🙂', 'Good'),
  Mood('😄', 'Very good'),
];
