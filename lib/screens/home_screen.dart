import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:peb/constitution/constituion_screen.dart';
import 'package:peb/data/secret_tags.dart';
import 'package:peb/features/beer/screens/beer_passport_screen.dart';
import 'package:peb/features/rpg/screens/rpg_home_screen.dart';
import 'package:peb/feedback/screens/feedback_screens.dart';
import 'package:peb/services/ghost_services.dart';
import 'package:peb/services/secret_tag_service.dart';
import 'package:peb/social/data/social_repository.dart';
import 'package:peb/social/screens/social_feed_screen.dart';
import 'package:peb/widgets/konami_detector.dart';
import '../data/tag_admin_repository.dart' hide TagsAdminScreen;
import '../data/profile_repository.dart';
import '../models/profile.dart';
import '../services/auth_service.dart';
import 'settings_screen.dart';
import 'tags_admin_screen.dart';
import 'home_games_screen.dart';
import 'home_gala_screen.dart';
import 'package:peb/fish/repositories/fish_repository.dart';
import 'package:peb/fish/widgets/fishbowl_background.dart';
import 'package:peb/fish/screens/fish_pack_screen.dart';
import '../albums/data/event_repository.dart';
import '../albums/data/photo_repository.dart';
import '../albums/screens/events_screen.dart';

class HomeScreen extends StatefulWidget  {
  const HomeScreen({
    super.key,
    required this.authService,
    required this.profileRepository,
  });

  final AuthService authService;
  final ProfileRepository profileRepository;
    @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _menuVisible = true;
  bool _fishEffectsEnabled = false;
  String? _currentFishbowlProfileId;
  void _openSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          authService: widget.authService,
          profileRepository: widget.profileRepository,
        ),
      ),
    );
  }

Future<void> runPhotoHashBackfill() async {
  final functions = FirebaseFunctions.instanceFor(region: 'europe-west1');
  final callable = functions.httpsCallable('backfillPhotoHashes');

  final result = await callable.call({
    'scanLimit': 5000,
    'processLimit': 1000,
    'force': false,
    'dryRun': false,
  });

  print(result.data);
}
  Future<void> _unlockNerdTag(BuildContext context, Profile profile) async {
    await SecretTagService(FirebaseFirestore.instance).unlockSecretTag(
      profile: profile,
      tag: nerdSecretTag,
    );

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Código Konami aceptado. Tag secreto desbloqueado: NERD 💚'),
      ),
    );
  }
  Widget _homeButton({
  required IconData icon,
  required String text,
  required VoidCallback onPressed,
}) {
  const gold = Color(0xFFD4AF37);

  return Center(
    child: SizedBox(
      width: 285,
      height: 46,
      child: OutlinedButton.icon(
        icon: Icon(icon, size: 18),
        label: Text(text),
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.black.withOpacity(0.82),
          foregroundColor: gold,
          side: const BorderSide(color: gold, width: 1.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    ),
  );
}
  @override
Widget build(BuildContext context) {
  return FutureBuilder<String?>(
    future: widget.authService.getSelectedProfileId(),
    builder: (context, snapId) {
      final profileId = snapId.data;

      if (profileId == null) {
        return const Scaffold(
          body: Center(child: Text('No hay perfil seleccionado.')),
        );
      }

      return FutureBuilder<Profile?>(
        future: widget.profileRepository.getProfileById(profileId),
        builder: (context, snapProfile) {
          if (!snapProfile.hasData) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          final profile = snapProfile.data;

          if (profile == null) {
            return const Scaffold(
              body: Center(child: Text('Perfil no encontrado.')),
            );
          }

          WidgetsBinding.instance.addPostFrameCallback((_) {
            GhostService(FirebaseFirestore.instance).registerSilentVisit(profile);
          });

          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance.collection('magicAppBlocks')
                .doc(profileId).snapshots(),
            builder: (context, blockSnap) {
              final until = blockSnap.data?.data()?['until'];
              if (until is Timestamp && DateTime.now().isBefore(until.toDate())) {
                return Scaffold(
                  backgroundColor: const Color(0xFF13201B),
                  body: SafeArea(child: Center(child: Padding(
                    padding: const EdgeInsets.all(26),
                    child: Column(mainAxisSize: MainAxisSize.min,children:[
                      const Icon(Icons.lock_clock_rounded,size:70,color:Color(0xFFD4AF37)),
                      const SizedBox(height:18),
                      const Text('BLOCK APP',style:TextStyle(color:Colors.white,
                        fontSize:28,fontWeight:FontWeight.w800)),
                      const SizedBox(height:10),
                      const Text('Un Mago ha bloqueado este perfil temporalmente.',
                        style:TextStyle(color:Colors.white70),textAlign:TextAlign.center),
                      const SizedBox(height:12),
                      Text('Hasta: ${until.toDate().toLocal()}',
                        style:const TextStyle(color:Color(0xFFD4AF37))),
                      const SizedBox(height:15),
                      TextButton(onPressed:()=>_openSettings(context),
                        child:const Text('Ajustes')),
                    ]),
                  ))),
                );
              }
              return StreamBuilder<List<Profile>>(
            stream: widget.profileRepository.watchProfiles(),
            builder: (context, profilesSnap) {
              final profiles = profilesSnap.data?.isNotEmpty == true
                  ? profilesSnap.data!
                  : <Profile>[profile];

              _currentFishbowlProfileId ??= profile.id;

              final currentIndex = profiles.indexWhere(
                (p) => p.id == _currentFishbowlProfileId,
              );

              final safeIndex = currentIndex == -1 ? 0 : currentIndex;
              final currentFishbowlProfile = profiles[safeIndex];

              void previousFishbowl() {
                setState(() {
                  final nextIndex =
                      safeIndex == 0 ? profiles.length - 1 : safeIndex - 1;
                  _currentFishbowlProfileId = profiles[nextIndex].id;
                });
              }

              void nextFishbowl() {
                setState(() {
                  final nextIndex =
                      safeIndex == profiles.length - 1 ? 0 : safeIndex + 1;
                  _currentFishbowlProfileId = profiles[nextIndex].id;
                });
              }

              return Scaffold(
                extendBodyBehindAppBar: true,
                appBar: AppBar(
                  title: Text('PEB · ${profile.name}',
                     style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing:0.3)),
                  backgroundColor: Colors.black.withOpacity(0.18),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  actions: [
                    IconButton(
                        icon: Icon(
                          _fishEffectsEnabled ? Icons.auto_awesome : Icons.auto_awesome_outlined,
                        ),
                        onPressed: () {
                          setState(() {
                            _fishEffectsEnabled = !_fishEffectsEnabled;
                          });
                        },
                      ),
                    IconButton(
                      icon: Icon(
                        _menuVisible
                            ? Icons.visibility_off
                            : Icons.visibility,
                      ),
                      onPressed: () {
                        setState(() {
                          _menuVisible = !_menuVisible;
                        });
                      },
                    ),
                    IconButton(
                      tooltip: 'Ajustes',
                       icon: const Icon(Icons.settings),
                      onPressed: () => _openSettings(context),
                    ),
                  ],
                ),
                body: Stack(
                  children: [
                    FishbowlBackground(
                      profileId: currentFishbowlProfile.id,
                      repository: FishRepository(FirebaseFirestore.instance),
                      profileRepository: widget.profileRepository,
                      effectsEnabled: _fishEffectsEnabled,
                    ),
                    const SizedBox(height: 10),
                    Positioned(
                      top: kToolbarHeight + 74,
                      left: 16,
                      right: 16,
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: profiles.length <= 1
                                ? null
                                : previousFishbowl,
                            icon: const Icon(Icons.chevron_left),
                            color: const Color(0xFFD4AF37),
                            style: IconButton.styleFrom(
                              backgroundColor:
                                  Colors.black.withOpacity(0.75),
                            ),
                          ),
                          
                          Expanded(
                            child: Container(
                              height: 46,
                              alignment: Alignment.center,
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.78),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFFD4AF37),
                                  width: 1.4,
                                ),
                              ),
                              child: Text(
                                currentFishbowlProfile.id == profile.id
                                    ? 'Tu granja'
                                    : 'Granja de ${currentFishbowlProfile.name}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFFD4AF37),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed:
                                profiles.length <= 1 ? null : nextFishbowl,
                            icon: const Icon(Icons.chevron_right),
                            color: const Color(0xFFD4AF37),
                            style: IconButton.styleFrom(
                              backgroundColor:
                                  Colors.black.withOpacity(0.75),
                            ),
                          ),
                        ],
                      ),
                    ),

                    IgnorePointer(
                      ignoring: !_menuVisible,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 250),
                        opacity: _menuVisible ? 1 : 0,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: ConstrainedBox(
                            constraints:
                                const BoxConstraints(maxWidth: 420),
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: SizedBox(
                                height: (MediaQuery.sizeOf(context).height - 215).clamp(250, 720).toDouble(),
                                child: SingleChildScrollView(
                                  physics: const BouncingScrollPhysics(),
                                  child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment:
                                    CrossAxisAlignment.stretch,
                                children: [
                                  
                                  const SizedBox(height: 10),

                                  _homeButton(
                                    icon: Icons.menu_book_outlined,
                                    text: 'Constitución',
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const ConstitutionScreen(),
                                        ),
                                      );
                                    },
                                  ),

                                  const SizedBox(height: 10),

                                  _homeButton(
                                    icon: Icons.photo_library_outlined,
                                    text: 'Álbumes',
                                    onPressed: () {
                                      final eventRepo = EventRepository(
                                        firestore:
                                            FirebaseFirestore.instance,
                                      );
                                      final photoRepo = PhotoRepository(
                                        firestore:
                                            FirebaseFirestore.instance,
                                        storage: FirebaseStorage.instance,
                                      );

                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => EventsScreen(
                                            eventRepository: eventRepo,
                                            photoRepository: photoRepo,
                                            profileRepository:
                                                widget.profileRepository,
                                            currentProfile: profile,
                                          ),
                                        ),
                                      );
                                    },
                                  ),

                                  const SizedBox(height: 10),

                                  _homeButton(
                                    icon: Icons.emoji_events_outlined,
                                    text: 'Gala',
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => HomeGalaScreen(
                                            currentProfile: profile,
                                            profileRepository:
                                                widget.profileRepository,
                                          ),
                                        ),
                                      );
                                    },
                                  ),

                                  const SizedBox(height: 10),

                                  if (profile.role == 'ORGANIZADOR' ||
                                      profile.role == 'DIOS' ||
                                      profile.role == 'ADMIN') ...[
                                    _homeButton(
                                      icon: Icons.sell,
                                      text: 'Gestionar tags',
                                      onPressed: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => TagsAdminScreen(
                                              currentRole: profile.role,
                                              repo: TagAdminRepository(
                                                FirebaseFirestore.instance,
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                    const SizedBox(height: 10),
                                  ],

                                  StreamBuilder<int>(
                                    stream: SocialRepository(
                                      firestore:
                                          FirebaseFirestore.instance,
                                      storage: FirebaseStorage.instance,
                                    ).watchTotalUnreadCount(profile.id),
                                    builder: (context, unreadSnap) {
                                      final unread = unreadSnap.data ?? 0;

                                      return Center(
                                        child: SizedBox(
                                          width: 285,
                                          height: 46,
                                          child: OutlinedButton.icon(
                                            icon: Stack(
                                              clipBehavior: Clip.none,
                                              children: [
                                                const Icon(
                                                  Icons.public,
                                                  size: 18,
                                                ),
                                                if (unread > 0)
                                                  Positioned(
                                                    right: -7,
                                                    top: -7,
                                                    child: Container(
                                                      width: 17,
                                                      height: 17,
                                                      alignment:
                                                          Alignment.center,
                                                      decoration:
                                                          const BoxDecoration(
                                                        color: Colors.red,
                                                        shape:
                                                            BoxShape.circle,
                                                      ),
                                                      child: Text(
                                                        unread > 9
                                                            ? '9+'
                                                            : '$unread',
                                                        style:
                                                            const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 9,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            label:
                                                const Text('Muro social'),
                                            style:
                                                OutlinedButton.styleFrom(
                                              backgroundColor: Colors.black
                                                  .withOpacity(0.82),
                                              foregroundColor:
                                                  const Color(0xFFD4AF37),
                                              side: const BorderSide(
                                                color: Color(0xFFD4AF37),
                                                width: 1.4,
                                              ),
                                              shape:
                                                  RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                              ),
                                              textStyle: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            onPressed: () {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      SocialFeedScreen(
                                                    currentProfile: profile,
                                                    profileRepository: widget
                                                        .profileRepository,
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 10),
                                  _homeButton(
                                    icon: Icons.sports_bar_outlined,
                                    text: 'Pasaporte Cervecero',
                                    onPressed: () {{
                                      Navigator.push(context, MaterialPageRoute(
                                        builder: (_) => BeerPassportScreen(
                                          currentProfile: profile,
                                          profileRepository: widget.profileRepository,
                                          ),
                                        ));
                                      }},
                                    ),
                                  const SizedBox(height: 10),
                                  _homeButton(
                                    icon: Icons.shield_outlined,
                                    text: 'RPG',
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => RpgHomeScreen(
                                            currentProfileId: profileId,
                                            profileRepository: widget.profileRepository,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 10),
                                  _homeButton(
                                    icon: Icons.sports_esports_outlined,
                                    text: 'Juegos',
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => HomeGamesScreen(
                                            currentProfile: profile,
                                            profileRepository:
                                                widget.profileRepository,
                                          ),
                                        ),
                                      );
                                    },
                                  ),

                                  const SizedBox(height: 25),

                                  Text(
                                    'Rol: ${profile.role}',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      shadows: [
                                        Shadow(
                                          blurRadius: 6,
                                          color: Colors.black,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
             },
           );
        },
      );
    },
  );
}
}