/// Body map: which part of the body and what it feels like become one diary sentence.
/// Pure logic (no screen), so it is easy to test and to explain.

enum BodyPart {
  head('head'),
  chest('chest'),
  stomach('stomach'),
  rightArm('right arm'), // On the picture the person's right arm is on the left.
  leftArm('left arm'),
  rightLeg('right leg'),
  leftLeg('left leg'),
  back('back'),
  wholeBody('whole body');

  const BodyPart(this.label);

  /// Words used in the sentences and on the screen.
  final String label;
}

enum Sensation {
  pain('Pain'),
  itching('Itching'),
  rash('Rash'),
  swelling('Swelling'),
  numbness('Numbness');

  const Sensation(this.label);

  final String label;
}

/// One short sentence for the diary, for example "I have chest pain."
/// The words are chosen so that the symptom finder understands them ("headache", "chest pain").
String bodySentence(BodyPart part, Sensation sensation) {
  final whole = part == BodyPart.wholeBody;
  switch (sensation) {
    case Sensation.pain:
      if (part == BodyPart.head) return 'I have a headache.';
      if (whole) return 'I have pain all over my body.';
      return 'I have ${part.label} pain.';
    case Sensation.itching:
      return whole
          ? 'I have itching all over my body.'
          : 'I have itching on my ${part.label}.';
    case Sensation.rash:
      return whole
          ? 'I have a rash all over my body.'
          : 'I have a rash on my ${part.label}.';
    case Sensation.swelling:
      return whole
          ? 'I have swelling all over my body.'
          : 'I have swelling in my ${part.label}.';
    case Sensation.numbness:
      return whole
          ? 'I feel numbness all over my body.'
          : 'I feel numbness in my ${part.label}.';
  }
}
