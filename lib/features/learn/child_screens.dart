import 'package:flutter/material.dart';

import 'content.dart';
import 'parent_screen.dart';
import 'progress.dart';
import 'voice.dart';
import 'widgets.dart';

/// Picture and name of a child, small enough for a corner.
class ChildButton extends StatelessWidget {
  const ChildButton({super.key, required this.child, required this.onTap});
  final Child child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => BigButton(
    key: const ValueKey('switch_child'),
    semanticLabel: '${child.name}. Tap to change who is playing.',
    onTap: onTap,
    color: Colors.white,
    edge: const Color(0xFFB9D7EA),
    radius: 20,
    padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Picture(pictureAsset(child.picture), size: 36),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            child.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

/// "Who is playing today?" One tap on a picture starts that child's app.
class WhoPlaysScreen extends StatefulWidget {
  const WhoPlaysScreen({super.key, required this.progress, required this.voice, required this.onChosen});
  final LearnProgress progress;
  final LearnVoice voice;
  final VoidCallback onChosen;

  @override
  State<WhoPlaysScreen> createState() => _WhoPlaysScreenState();
}

class _WhoPlaysScreenState extends State<WhoPlaysScreen> {
  @override
  void initState() {
    super.initState();
    widget.voice.say([Say.whoPlays]);
  }

  void _choose(Child child) {
    widget.progress.choose(child);
    widget.onChosen();
  }

  @override
  Widget build(BuildContext context) => LearnPage(
    child: ListenableBuilder(
      listenable: widget.progress,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          PipSays(Say.whoPlays, size: 92, onTap: () => widget.voice.say([Say.whoPlays])),
          const SizedBox(height: 24),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            childAspectRatio: 0.85,
            children: [
              for (final child in widget.progress.children)
                BigButton(
                  key: ValueKey('child_${child.id}'),
                  semanticLabel: '${child.name}, ${child.stars} stars',
                  onTap: () => _choose(child),
                  color: Colors.white,
                  edge: LearnColors.star,
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Expanded(child: Picture(pictureAsset(child.picture), size: double.infinity)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          child.name,
                          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star_rounded, color: LearnColors.star, size: 28),
                          Text(' ${child.stars}', style: const TextStyle(fontSize: 22)),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (widget.progress.children.length < LearnProgress.maxChildren)
            Center(
              child: TextButton.icon(
                key: const ValueKey('add_child'),
                onPressed: () => addChildWithGate(context, widget.progress, widget.voice),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Add a child', style: TextStyle(fontSize: 20)),
                style: TextButton.styleFrom(
                  foregroundColor: LearnColors.softInk,
                  minimumSize: const Size(48, 48),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Asks the sum for parents first, so children do not fill the list by playing.
Future<void> addChildWithGate(BuildContext context, LearnProgress progress, LearnVoice voice) async {
  voice.stop();
  final ok = await showDialog<bool>(context: context, builder: (_) => const ParentGate());
  if (ok == true && context.mounted) await editChild(context, progress, voice);
}

/// Opens the name page for a new child, or for [child].
Future<void> editChild(BuildContext context, LearnProgress progress, LearnVoice voice, [Child? child]) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ChildFormScreen(
          progress: progress,
          voice: voice,
          child: child,
          onSaved: () => Navigator.of(context).pop(),
        ),
      ),
    );

/// Name and picture of one child. Also the very first page of the app.
class ChildFormScreen extends StatefulWidget {
  const ChildFormScreen({
    super.key,
    required this.progress,
    required this.voice,
    required this.onSaved,
    this.child,
  });
  final LearnProgress progress;
  final LearnVoice voice;
  final VoidCallback onSaved;

  /// The child to change, or null for a new one.
  final Child? child;

  @override
  State<ChildFormScreen> createState() => _ChildFormScreenState();
}

class _ChildFormScreenState extends State<ChildFormScreen> {
  late final _name = TextEditingController(text: widget.child?.name);

  // A new child starts with a picture nobody has yet, so two children who can
  // not read each other's names still tell them apart.
  late String _picture =
      widget.child?.picture ??
      Child.pictures.firstWhere(
        (p) => widget.progress.children.every((c) => c.picture != p),
        orElse: () => Child.pictures.first,
      );
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.child == null) widget.voice.say([Say.yourName]);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty || _saving) return;
    _saving = true;
    final child = widget.child;
    await (child == null
        ? widget.progress.addChild(name, _picture)
        : widget.progress.changeChild(child, name, _picture));
    if (mounted) widget.onSaved();
  }

  @override
  Widget build(BuildContext context) {
    final waiting = widget.progress.hasChildren ? 0 : widget.progress.waitingStars;
    return Scaffold(
      appBar: Navigator.of(context).canPop() ? AppBar(backgroundColor: LearnColors.sky) : null,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                PipSays(Say.yourName, onTap: () => widget.voice.say([Say.yourName])),
                const SizedBox(height: 16),
                TextField(
                  key: const ValueKey('name'),
                  controller: _name,
                  maxLength: 14,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  autocorrect: false,
                  enableSuggestions: false,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    labelText: 'Name',
                    filled: true,
                    fillColor: Colors.white,
                    counterText: '',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(22)),
                  ),
                ),
                const SizedBox(height: 16),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 4,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  children: [
                    for (final p in Child.pictures)
                      Semantics(
                        selected: p == _picture,
                        child: BigButton(
                          key: ValueKey('picture_$p'),
                          semanticLabel: p,
                          onTap: () => setState(() => _picture = p),
                          color: p == _picture ? LearnColors.star : Colors.white,
                          edge: p == _picture ? null : const Color(0xFFB9D7EA),
                          radius: 20,
                          padding: const EdgeInsets.all(8),
                          child: Picture(pictureAsset(p), size: double.infinity),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                BigButton(
                  key: const ValueKey('save_child'),
                  semanticLabel: 'Save',
                  onTap: _name.text.trim().isEmpty ? null : _save,
                  color: _name.text.trim().isEmpty ? const Color(0xFFB4BDCB) : LearnColors.go,
                  child: const Center(child: Icon(Icons.check_rounded, size: 44, color: Colors.white)),
                ),
                const SizedBox(height: 16),
                if (widget.child == null)
                  Text(
                    [
                      if (waiting > 0)
                        'For parents: the $waiting stars earned so far go to this first child.',
                      if (!widget.progress.hasChildren) 'You can add more children on the next page.',
                      'Names stay on this device.',
                    ].join(' '),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16, color: LearnColors.softInk),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
