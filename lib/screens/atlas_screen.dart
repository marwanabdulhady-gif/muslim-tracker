import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/atlas_data.dart';
import '../data/three_scene.dart';
import '../l10n/app_localizations.dart';
import '../providers/companion_provider.dart';
import '../services/paper_sounds.dart';
import '../theme/app_palette.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/three_scene/three_scene_art.dart';
import '../widgets/ui/motion.dart';
import '../widgets/ui/paper_button.dart';

/// The atlas the «لبّس المرشد» wardrobe is drawn from: the old houses and
/// rooms of fifteen countries, and the plates their attire came from. The
/// pictures here are the atlas's own plates; the little house on every card
/// is drawn by hand, like the coach.
class AtlasScreen extends ConsumerStatefulWidget {
  const AtlasScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AtlasScreen()));

  @override
  ConsumerState<AtlasScreen> createState() => _AtlasScreenState();
}

class _AtlasScreenState extends ConsumerState<AtlasScreen> {
  bool _clothes = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.paper,
      body: PaperBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(28, 12, 28, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(l10n.get('atlasTitle'), style: context.text.displaySmall?.copyWith(color: p.ink, height: 1.15)),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.close),
                      color: p.ink,
                      tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(28, 2, 28, 0),
                child: Text(l10n.get('atlasSub'), style: context.text.bodyMedium?.copyWith(color: p.muted)),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(28, 10, 28, 0),
                child: Row(
                  children: [
                    for (final (what, label) in [(false, 'atlasHouses'), (true, 'atlasClothes')])
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: _clothes == what,
                          child: TapScale(
                            onTap: () {
                              PaperSounds.play(PaperSound.page);
                              setState(() => _clothes = what);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: _clothes == what ? p.pen : p.border,
                                    width: _clothes == what ? 2.6 : 1,
                                  ),
                                ),
                              ),
                              child: Text(l10n.get(label), style: context.text.titleMedium?.copyWith(color: _clothes == what ? p.ink : p.muted)),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: _clothes ? const _Plates() : const _Houses(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The fifteen countries as cards on the shelf, each with its hand-drawn
/// house.
class _Houses extends StatelessWidget {
  const _Houses();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return GridView.builder(
      padding: const EdgeInsetsDirectional.fromSTEB(28, 16, 28, 24),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 180,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 0.82,
      ),
      itemCount: atlasCountries.length,
      itemBuilder: (context, i) {
        final country = atlasCountries[i];
        final name = l10n.get('roomLook_${country.id}');
        return Semantics(
          button: true,
          label: name,
          child: TapScale(
            onTap: () {
              PaperSounds.play(PaperSound.page);
              Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _CountryPage(country)));
            },
            child: SketchBorder(
              color: p.border,
              seed: 40 + i,
              fill: p.card,
              padding: const EdgeInsets.all(8),
              child: Column(
                children: [
                  Expanded(child: Center(child: Illustration(painter: country.house, color: p.pen, size: 96, still: 0.5))),
                  const SizedBox(height: 6),
                  Text(name, textAlign: TextAlign.center, style: context.text.titleSmall?.copyWith(color: p.ink, height: 1.2), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// One country's two house plates and how the coach dresses there.
class _CountryPage extends ConsumerWidget {
  final AtlasCountry country;
  const _CountryPage(this.country);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final name = l10n.get('roomLook_${country.id}');
    // The 3D book's country that wears this country's attire and lives in its house.
    final book = threeSceneCountries[country.person.clamp(0, threeSceneCountries.length - 1)];

    Widget plate(String asset, String label) => Semantics(
          label: label,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.asset(asset, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
          ),
        );

    Widget line(String title, String body) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.text.titleSmall?.copyWith(color: p.pen)),
              const SizedBox(height: 3),
              Text(body, style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.5)),
            ],
          ),
        );

    return Scaffold(
      backgroundColor: p.paper,
      body: PaperBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsetsDirectional.fromSTEB(28, 14, 28, 28),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${l10n.get('atlasHouseOf')} $name',
                      style: context.text.displaySmall?.copyWith(color: p.ink, height: 1.15),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.close),
                    color: p.ink,
                    tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Center(child: Illustration(painter: country.house, color: p.pen, size: 140, still: 0.5)),
              Text(country.houseTitle(l10n), textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.ink)),
              const SizedBox(height: 4),
              Text(country.marks(l10n), textAlign: TextAlign.center, style: context.text.bodySmall?.copyWith(color: p.muted)),
              const SizedBox(height: 14),
              plate(country.roomAsset, '${country.houseTitle(l10n)} — ${l10n.get('atlasRoom')}'),
              const SizedBox(height: 12),
              plate(country.houseAsset, '${country.houseTitle(l10n)} — ${l10n.get('atlasHouse')}'),
              const SizedBox(height: 18),
              // The same house and its people as the 3D book of «بيوت المرشد» paints them.
              Text(l10n.get('sceneBookTitle'), style: context.text.titleSmall?.copyWith(color: p.pen)),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ThreeScenePicture(book.roomAsset, fit: BoxFit.cover, label: '${threeSceneHouse(book, l10n)} — ${l10n.get('atlasRoom')}'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: ThreeScenePicture(book.houseAsset, label: threeSceneHouse(book, l10n))),
                  const SizedBox(width: 10),
                  Expanded(child: ThreeScenePicture(book.personAsset(her: false), label: threeSceneName(book, l10n))),
                  const SizedBox(width: 10),
                  Expanded(child: ThreeScenePicture(book.personAsset(her: true), label: threeSceneName(book, l10n))),
                ],
              ),
              line(l10n.get('atlasArch'), country.arch(l10n)),
              line(l10n.get('atlasAttire'), country.attire(l10n)),
              line(l10n.get('atlasBeard'), country.beard(l10n)),
              line(l10n.get('atlasHijabStyle'), country.hijab(l10n)),
              line(l10n.get('atlasExtras'), country.extras(l10n)),
              const SizedBox(height: 18),
              Center(
                child: PaperButton(
                  label: l10n.fmt('atlasWear', {'c': name}),
                  filled: true,
                  onTap: () {
                    PaperSounds.play(PaperSound.check);
                    ref.read(coachLookProvider.notifier).set(ref.read(coachLookProvider).copyWith(person: country.person, head: -1, headColor: -1, clothes: -1, skin: -1));
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(content: Text(l10n.fmt('atlasWorn', {'c': name}))));
                    Navigator.of(context).maybePop();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The attire and guide plates, one under the other like pages in the atlas.
class _Plates extends StatelessWidget {
  const _Plates();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return ListView.builder(
      padding: const EdgeInsetsDirectional.fromSTEB(28, 16, 28, 24),
      itemCount: atlasPlates.length,
      itemBuilder: (context, i) {
        final plate = atlasPlates[i];
        final ar = l10n.isRtl;
        return Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ar ? plate.titleAr : plate.titleEn, style: context.text.titleMedium?.copyWith(color: p.ink)),
              Text(ar ? plate.subAr : plate.subEn, style: context.text.bodySmall?.copyWith(color: p.muted)),
              const SizedBox(height: 8),
              Semantics(
                label: ar ? plate.titleAr : plate.titleEn,
                child: SketchBorder(
                  color: p.border,
                  seed: 70 + i,
                  fill: p.card,
                  padding: const EdgeInsets.all(8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(plate.asset, fit: BoxFit.contain, width: double.infinity, filterQuality: FilterQuality.medium),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
