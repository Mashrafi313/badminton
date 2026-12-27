import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app/app_scope.dart';
import '../../app/palette.dart';
import '../../app/widgets.dart';
import '../../core/catalog.dart';
import '../../core/character.dart';
import '../../core/peer_link.dart';
import '../arenas/arena_row.dart';
import '../characters/widgets/athlete_preview.dart';
import '../match/application/match_setups.dart';
import '../match/ui/match_screen.dart';
import '../shop/racket_care.dart';
import 'peer_match.dart';
import 'talk_button.dart';

/// Finds the other phone, then lets the host start the match.
class LobbyScreen extends StatefulWidget {
  const LobbyScreen({
    this.player,
    this.friend,
    this.points = 7,
    this.arena,
    this.onResult,
    super.key,
  });

  /// Who plays on this phone. Defaults to the chosen character.
  final Character? player;

  /// Who the friend plays, when a tournament has already decided it.
  final Character? friend;
  final int points;

  /// Where to play, when a tournament has already decided it.
  final Arena? arena;
  final void Function(int left, int right)? onResult;

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  PeerMatch? _peer;
  PeerRoute _route = PeerRoute.available.firstOrNull ?? PeerRoute.wifi;
  bool _inMatch = false;
  late int _points = widget.points;
  late Arena _arena = widget.arena ?? Arena.village;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _peer ??= _createPeer();
    _peer!.setWorn(AppScope.progressOf(context).isRacketWorn);
  }

  PeerMatch _createPeer() {
    final progress = AppScope.progressOf(context);
    final me = widget.player ?? progress.character;
    return PeerMatch(
        link: _route.open(),
        // Sent as they look now, including shop outfits.
        me: Character(
          id: me.id,
          name: me.name,
          gender: me.gender,
          look: progress.dressed(me),
        ),
        moveAssist: progress.moveAssist,
      )
      ..setWorn(progress.isRacketWorn)
      ..addListener(_onChange);
  }

  void _chooseRoute(PeerRoute route) {
    if (route == _route) return;
    _closePeer();
    setState(() {
      _route = route;
      _peer = _createPeer();
    });
  }

  void _closePeer() => _peer!
    ..removeListener(_onChange)
    ..leave()
    ..dispose();

  @override
  void dispose() {
    _closePeer();
    super.dispose();
  }

  void _onChange() {
    if (!mounted) return;
    setState(() {});
    if (_peer!.rules == null || _inMatch) return;
    _inMatch = true;
    _openMatch();
  }

  Future<void> _openMatch() async {
    final peer = _peer!;
    await Navigator.of(context).push(
      MatchScreen.route(
        peerSetup(AppScope.progressOf(context), peer),
        peer: peer,
        onResult: widget.onResult,
      ),
    );
    _inMatch = false;
    if (!mounted) return;
    peer.leave();
    // A tournament match is played once, so go back to the table.
    if (widget.onResult != null) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final peer = _peer!;
    return PageFrame(
      title: 'Two players',
      child: Padding(
        padding: EdgeInsets.only(bottom: 16.h),
        child: Column(
          children: [
            const RacketNotice(),
            Expanded(
              child: switch (peer.stage) {
                // The phone with the tournament table has to run its matches.
                PeerStage.idle => _Choose(
                  route: _route,
                  onRoute: _chooseRoute,
                  onHost: peer.host,
                  onJoin: widget.friend == null ? _join : null,
                  onAnyone:
                      _route == PeerRoute.internet && widget.friend == null
                      ? peer.scan
                      : null,
                ),
                PeerStage.hosting when _route == PeerRoute.internet => _Status(
                  title: 'Room code: ${peer.phoneName}',
                  body:
                      'Send this code to your friend. On their phone, open '
                      'Two players, choose Internet, tap Join and type it in.',
                  busy: true,
                  action: 'Cancel',
                  onAction: peer.leave,
                ),
                PeerStage.scanning when _route == PeerRoute.internet => _Status(
                  title: 'Looking for a player',
                  body:
                      'You will play the next person who is looking too. '
                      'This can take a while.',
                  busy: true,
                  action: 'Cancel',
                  onAction: peer.leave,
                ),
                PeerStage.hosting => _Status(
                  title: 'Waiting for a friend',
                  body:
                      'On the other phone, open Two players, choose '
                      '${_route.label}, tap Join, then pick "${peer.phoneName}".',
                  busy: true,
                  action: 'Cancel',
                  onAction: peer.leave,
                ),
                PeerStage.scanning => _DeviceList(peer: peer),
                PeerStage.connecting => _Status(
                  title: 'Connecting',
                  body: switch (_route) {
                    PeerRoute.wifi => 'Keep both phones on the same Wi-Fi.',
                    PeerRoute.bluetooth =>
                      'Keep the two phones close together.',
                    PeerRoute.internet => 'This takes a few seconds.',
                  },
                  busy: true,
                  action: 'Cancel',
                  onAction: peer.leave,
                ),
                PeerStage.connected => _Ready(
                  peer: peer,
                  friend: widget.friend,
                  points: _points,
                  arena: _arena,
                  isArenaFixed: widget.arena != null,
                  onPoints: (p) => setState(() => _points = p),
                  onArena: (a) => setState(() => _arena = a),
                ),
                PeerStage.failed => _Status(
                  title: 'Could not connect',
                  body: _explain(peer.failure),
                  action: 'Try again',
                  onAction: peer.leave,
                ),
                PeerStage.lost => _Status(
                  title: 'Your friend left',
                  body: 'The connection to the other phone has ended.',
                  action: 'OK',
                  onAction: peer.leave,
                ),
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _join() async {
    final peer = _peer!;
    if (_route != PeerRoute.internet) return peer.scan();
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _CodeDialog(),
    );
    if (code == null || !mounted) return;
    peer
      ..isHost = false
      ..join(PeerDevice(name: code, address: code, paired: false));
  }

  String _explain(String reason) => switch (reason) {
    'noInternet' =>
      'Check that this phone is connected to the internet, then try again.',
    'noRoom' => 'No room has that code. Check it with your friend.',
    'nobody' => 'Nobody joined. Try again a little later.',
    'permission' =>
      'Allow Nearby devices for Badminton in your phone settings. On older '
          'phones this is called Location.',
    'declined' => 'Bluetooth has to be on and visible to play together.',
    'noNetwork' =>
      'Connect both phones to the same Wi-Fi, or turn on the hotspot on one '
          'phone and connect the other phone to it.',
    'unreachable' =>
      'Check that the other phone shows "Waiting for a friend", then try '
          'again.',
    'version' => 'Both phones need the same version of the game.',
    'unsupported' => 'This phone has no Bluetooth.',
    _ => switch (_route) {
      PeerRoute.wifi =>
        'Turn Wi-Fi off and on again on both phones, then try again.',
      PeerRoute.bluetooth =>
        'Turn Bluetooth off and on again on both phones, then try again.',
      PeerRoute.internet => 'Something went wrong. Try again.',
    },
  };
}

class _Choose extends StatelessWidget {
  const _Choose({
    required this.route,
    required this.onRoute,
    required this.onHost,
    required this.onJoin,
    this.onAnyone,
  });

  final PeerRoute route;
  final ValueChanged<PeerRoute> onRoute;
  final VoidCallback onHost;
  final VoidCallback? onJoin;

  /// Plays a stranger. Only over the internet.
  final VoidCallback? onAnyone;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 10.h,
    children: [
      ChoiceRow(
        label: 'Connect',
        options: {for (final r in PeerRoute.available) r: r.label},
        selected: route,
        onSelected: onRoute,
      ),
      Expanded(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16.r,
          children: [
            if (onAnyone case final onAnyone?)
              Expanded(
                child: BigChoice(
                  icon: Icons.public_rounded,
                  title: 'Play anyone',
                  subtitle: 'Meet another player online',
                  onTap: onAnyone,
                ),
              ),
            Expanded(
              child: BigChoice(
                icon: Icons.wifi_tethering_rounded,
                title: 'Host',
                subtitle: route == PeerRoute.internet
                    ? 'Get a code for a friend'
                    : 'Start here on the first phone',
                onTap: onHost,
              ),
            ),
            if (onJoin case final onJoin?)
              Expanded(
                child: BigChoice(
                  icon: switch (route) {
                    PeerRoute.wifi => Icons.wifi_find_rounded,
                    PeerRoute.bluetooth => Icons.bluetooth_searching_rounded,
                    PeerRoute.internet => Icons.dialpad_rounded,
                  },
                  title: 'Join',
                  subtitle: route == PeerRoute.internet
                      ? 'Type a friend\'s code'
                      : 'Find the phone that is hosting',
                  onTap: onJoin,
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

class _CodeDialog extends StatefulWidget {
  const _CodeDialog();

  @override
  State<_CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<_CodeDialog> {
  final TextEditingController _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _submit() {
    final code = _code.text.trim().toUpperCase();
    if (code.isNotEmpty) Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    // Leaves room for the keyboard on a phone held sideways.
    scrollable: true,
    title: const Text('Room code'),
    content: TextField(
      controller: _code,
      autofocus: true,
      autocorrect: false,
      maxLength: 5,
      textCapitalization: TextCapitalization.characters,
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _submit, child: const Text('Join')),
    ],
  );
}

class _Status extends StatelessWidget {
  const _Status({
    required this.title,
    required this.body,
    required this.action,
    required this.onAction,
    this.busy = false,
  });

  final String title;
  final String body;
  final String action;
  final VoidCallback onAction;
  final bool busy;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      child: Column(
        spacing: 14.r,
        children: [
          if (busy) const CircularProgressIndicator(),
          Text(
            title,
            style: TextStyle(fontSize: 26.sp, fontWeight: FontWeight.w900),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 480.w),
            child: Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16.sp, color: Palette.muted),
            ),
          ),
          PillButton(
            label: action,
            color: busy ? Palette.panelLight : Palette.lime,
            onPressed: onAction,
          ),
        ],
      ),
    ),
  );
}

class _DeviceList extends StatelessWidget {
  const _DeviceList({required this.peer});

  final PeerMatch peer;

  @override
  Widget build(BuildContext context) {
    final devices = peer.devices.values.toList();
    return Column(
      children: [
        // The buttons move below the text when there is no room beside it.
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12.r,
            runSpacing: 4.h,
            children: [
              Text(
                peer.isScanning
                    ? 'Looking for phones. Pick the one that is hosting.'
                    : devices.isEmpty
                    ? 'No phones found. Is the other phone hosting?'
                    : 'Pick the phone that is hosting.',
                style: TextStyle(fontSize: 16.sp, color: Palette.muted),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 12.r,
                children: [
                  if (peer.isScanning)
                    SizedBox.square(
                      dimension: 24.r,
                      child: const CircularProgressIndicator(strokeWidth: 3),
                    )
                  else
                    PillButton(label: 'Search again', onPressed: peer.scan),
                  PillButton(
                    label: 'Cancel',
                    color: Palette.panelLight,
                    onPressed: peer.leave,
                  ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: 10.h),
        Expanded(
          child: ListView.separated(
            itemCount: devices.length,
            separatorBuilder: (_, _) => SizedBox(height: 8.h),
            itemBuilder: (_, i) => Material(
              color: Palette.panel,
              borderRadius: BorderRadius.circular(16.r),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                leading: const Icon(
                  Icons.smartphone_rounded,
                  color: Palette.lime,
                ),
                title: Text(
                  devices[i].name,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                trailing: const Text('Join'),
                onTap: () => peer.join(devices[i]),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Ready extends StatelessWidget {
  const _Ready({
    required this.peer,
    required this.friend,
    required this.points,
    required this.arena,
    required this.isArenaFixed,
    required this.onPoints,
    required this.onArena,
  });

  final PeerMatch peer;
  final Character? friend;
  final int points;
  final Arena arena;
  final bool isArenaFixed;
  final ValueChanged<int> onPoints;
  final ValueChanged<Arena> onArena;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 16.r,
    children: [
      Expanded(
        flex: 2,
        child: Column(
          spacing: 6.h,
          children: [
            Expanded(child: _Side(peer.me)),
            TalkButton(peer: peer),
          ],
        ),
      ),
      Expanded(
        flex: 5,
        child: peer.isHost
            ? Column(
                spacing: 8.r,
                children: [
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        child: Column(
                          spacing: 8.r,
                          children: [
                            if (friend == null)
                              ChoiceRow(
                                label: 'Points',
                                options: const {7: '7', 11: '11', 21: '21'},
                                selected: points,
                                onSelected: onPoints,
                              ),
                            if (isArenaFixed)
                              Text('This tournament is at ${arena.label}')
                            else
                              ArenaRow(selected: arena, onSelected: onArena),
                          ],
                        ),
                      ),
                    ),
                  ),
                  PillButton(
                    label: 'Start match',
                    icon: Icons.play_arrow_rounded,
                    onPressed: () => peer.start(
                      PeerRules(points: points, arena: arena, guestAs: friend),
                    ),
                  ),
                ],
              )
            : _Status(
                title: 'Connected!',
                body: peer.rival!.id == guest.id
                    ? 'Your friend is choosing the arena.'
                    : '${peer.rival!.name} is choosing the arena.',
                busy: true,
                action: 'Leave',
                onAction: peer.leave,
              ),
      ),
      Expanded(flex: 2, child: _Side(friend ?? peer.rival!, facingLeft: true)),
    ],
  );
}

class _Side extends StatelessWidget {
  const _Side(this.character, {this.facingLeft = false});

  final Character character;
  final bool facingLeft;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: AthletePreview(look: character.look, facingLeft: facingLeft),
      ),
      SizedBox(height: 8.h),
      Text(
        facingLeft && character.id == guest.id ? 'Friend' : character.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w900),
      ),
    ],
  );
}
