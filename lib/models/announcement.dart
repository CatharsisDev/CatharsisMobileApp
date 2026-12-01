class Announcement {
  final String id;
  final String emoji;
  final String title;
  final String subtitle;
  final DateTime date;
  final String body;

  const Announcement({
    required this.id,
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.date,
    required this.body,
  });
}

/// Master list of in-app announcements — newest first.
/// Add a new entry here whenever you ship a notable update.
final List<Announcement> kAnnouncements = [
  Announcement(
    id: 'qotd_and_sharing_v1',
    emoji: '☀️',
    title: 'Question of the Day',
    subtitle: 'A new question every day — and new ways to share.',
    date: DateTime(2026, 12, 1),
    body:
        'Every day you\'ll now get one thought-provoking question as a notification. '
        'Tap it to write a reflection or share it with someone you\'d love to hear answer it. '
        'You can choose the time (or turn it off) under Settings → Question of the day.\n\n'
        'Sharing also got an upgrade: any card now turns into a beautiful story-sized image, '
        'ready for Instagram or WhatsApp. And after a Circle session, your recap shares '
        'with how many questions you matched on.\n\n',
  ),
  Announcement(
    id: 'circle_mode_v1',
    emoji: '⭕',
    title: 'Introducing Circle',
    subtitle: 'A new way to play Catharsis — together.',
    date: DateTime(2026, 6, 25),
    body:
        'Catharsis Circle is bringing the questions you always wanted to ask to your loved ones. '  
        'Start a session, share a code, and go through questions together - up to 4 people at once. '
        'See where your answers match, where they differ, and learn something new about each other.\n\n'
        'Perfect for a quiet night in, a road trip, a picnic or home party or really any moment when you want to go a little deeper than small talk.\n\n'
  ),
];
