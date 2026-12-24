import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

/// Every icon in the app: one family (Lucide) at one line weight, matching the
/// website. Pick by meaning here rather than importing the package elsewhere.
///
/// Sizes: 16 beside text, 20 in rows and buttons, 24 in bars, 32 when large.
abstract final class AppIcons {
  static const IconData add = LucideIcons300.plus;
  static const IconData alert = LucideIcons300.circleAlert;
  static const IconData arts = LucideIcons300.palette;
  static const IconData back = LucideIcons300.arrowLeft;
  static const IconData block = LucideIcons300.ban;
  static const IconData business = LucideIcons300.briefcase;
  static const IconData camera = LucideIcons300.camera;
  static const IconData more = LucideIcons300.ellipsis;
  static const IconData cancel = LucideIcons300.circleX;
  static const IconData card = LucideIcons300.creditCard;
  static const IconData celebrate = LucideIcons300.partyPopper;
  static const IconData chat = LucideIcons300.messageCircle;
  static const IconData check = LucideIcons300.check;
  static const IconData checkCircle = LucideIcons300.circleCheck;
  static const IconData chevronDown = LucideIcons300.chevronDown;
  static const IconData chevronRight = LucideIcons300.chevronRight;
  static const IconData close = LucideIcons300.x;
  static const IconData comedy = LucideIcons300.drama;
  static const IconData delete = LucideIcons300.trash2;
  static const IconData dine = LucideIcons300.utensils;
  static const IconData directions = LucideIcons300.navigation;
  static const IconData document = LucideIcons300.fileText;
  static const IconData edit = LucideIcons300.pencil;
  static const IconData education = LucideIcons300.graduationCap;
  static const IconData evening = LucideIcons300.moon;
  static const IconData eventBusy = LucideIcons300.calendarX;
  static const IconData eventConfirmed = LucideIcons300.calendarCheck;
  static const IconData events = LucideIcons300.calendarDays;
  static const IconData explore = LucideIcons300.compass;
  static const IconData film = LucideIcons300.clapperboard;
  static const IconData filters = LucideIcons300.slidersHorizontal;
  static const IconData forward = LucideIcons300.arrowRight;
  static const IconData fullscreen = LucideIcons300.maximize;
  static const IconData fullscreenExit = LucideIcons300.minimize;
  static const IconData gaming = LucideIcons300.gamepad2;
  static const IconData grid = LucideIcons300.layoutGrid;
  static const IconData hidden = LucideIcons300.eyeOff;
  static const IconData home = LucideIcons300.house;
  static const IconData image = LucideIcons300.image;
  static const IconData imageBroken = LucideIcons300.imageOff;
  static const IconData info = LucideIcons300.info;
  static const IconData linkBroken = LucideIcons300.unlink;
  static const IconData list = LucideIcons300.list;
  static const IconData lock = LucideIcons300.lock;
  static const IconData mailRead = LucideIcons300.mailCheck;
  static const IconData map = LucideIcons300.map;
  static const IconData music = LucideIcons300.music;
  static const IconData myLocation = LucideIcons300.locateFixed;
  static const IconData notifications = LucideIcons300.bell;
  static const IconData offline = LucideIcons300.cloudOff;
  static const IconData outdoors = LucideIcons300.mountain;
  static const IconData pause = LucideIcons300.pause;
  static const IconData pauseCircle = LucideIcons300.circlePause;
  static const IconData pending = LucideIcons300.hourglass;
  static const IconData people = LucideIcons300.users;
  static const IconData personRemove = LucideIcons300.userMinus;
  static const IconData photos = LucideIcons300.images;
  static const IconData place = LucideIcons300.mapPin;
  static const IconData play = LucideIcons300.play;
  static const IconData playCircle = LucideIcons300.circlePlay;
  static const IconData profile = LucideIcons300.user;
  static const IconData refund = LucideIcons300.undo2;
  static const IconData rescheduled = LucideIcons300.calendarClock;
  static const IconData refresh = LucideIcons300.refreshCw;
  static const IconData report = LucideIcons300.flag;
  static const IconData rupee = LucideIcons300.indianRupee;
  static const IconData save = LucideIcons300.heart;
  static const IconData search = LucideIcons300.search;
  static const IconData searchNone = LucideIcons300.searchX;
  static const IconData free = LucideIcons300.handHeart;
  static const IconData send = LucideIcons300.send;
  static const IconData share = LucideIcons300.share2;
  static const IconData signOut = LucideIcons300.logOut;
  static const IconData soundOff = LucideIcons300.volumeX;
  static const IconData soundOn = LucideIcons300.volume2;
  static const IconData sports = LucideIcons300.dumbbell;
  static const IconData star = LucideIcons300.star;
  static const IconData tech = LucideIcons300.cpu;
  static const IconData ticket = LucideIcons300.ticket;
  static const IconData time = LucideIcons300.clock;
  static const IconData verified = LucideIcons300.badgeCheck;
  static const IconData video = LucideIcons300.video;
  static const IconData warning = LucideIcons300.triangleAlert;
  static const IconData wellness = LucideIcons300.flower2;
  static const IconData workshop = LucideIcons300.hammer;
}

/// Heart used for saving: outlined, and filled only once saved.
class SaveHeart extends StatelessWidget {
  const SaveHeart({
    super.key,
    required this.saved,
    required this.size,
    required this.color,
  });

  final bool saved;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _HeartPainter(saved: saved, color: color),
  );
}

class _HeartPainter extends CustomPainter {
  const _HeartPainter({required this.saved, required this.color});

  final bool saved;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Lucide's own heart outline, drawn on its 24-unit grid.
    final path = Path()
      ..moveTo(2, 9.5)
      ..relativeArcToPoint(
        const Offset(9.591, -3.676),
        radius: const Radius.circular(5.5),
      )
      ..relativeArcToPoint(
        const Offset(0.818, 0),
        radius: const Radius.circular(0.56),
        clockwise: false,
      )
      ..arcToPoint(const Offset(22, 9.5), radius: const Radius.circular(5.49))
      ..relativeCubicTo(0, 2.29, -1.5, 4, -3, 5.5)
      ..relativeLineTo(-5.492, 5.313)
      ..relativeArcToPoint(
        const Offset(-3, 0.019),
        radius: const Radius.circular(2),
      )
      ..lineTo(5, 15)
      ..relativeCubicTo(-1.5, -1.5, -3, -3.2, -3, -5.5)
      ..close();
    canvas.scale(math.min(size.width, size.height) / 24);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.75
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, paint);
    if (saved) canvas.drawPath(path, paint..style = PaintingStyle.fill);
  }

  @override
  bool shouldRepaint(_HeartPainter old) =>
      old.saved != saved || old.color != color;
}
