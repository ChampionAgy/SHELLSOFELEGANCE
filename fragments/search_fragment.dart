import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:just_audio/just_audio.dart';
import 'package:smart_elegant/MyTheme/themes.dart';

class SearchFragment extends StatefulWidget {
  const SearchFragment({super.key});

  @override
  State<SearchFragment> createState() => _SearchFragmentState();
}

class _SearchFragmentState extends State<SearchFragment> {
  final OnAudioQuery _audioQuery = OnAudioQuery();
  final AudioPlayer _audioPlayer = AudioPlayer();

  bool _hasStorageAccess = false;
  bool _isLoadingTracks = true;
  List<SongModel> _allDeviceSongs = [];

  // Track positional states for global playlist step index navigation
  int _currentIndex = -1;
  SongModel? _currentPlayingSong;

  // Track toggle looping state explicitly
  bool _isLoopingEnabled = false;
  PersistentBottomSheetController? _sheetController;

  @override
  void initState() {
    super.initState();
    _checkStoragePermissions();
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _checkStoragePermissions() async {
    bool permissionStatus = await _audioQuery.permissionsStatus();
    if (!permissionStatus) {
      permissionStatus = await _audioQuery.permissionsRequest();
    }

    if (permissionStatus) {
      setState(() {
        _hasStorageAccess = true;
      });
      _indexLocalMachineAudio();
    } else {
      setState(() {
        _isLoadingTracks = false;
      });
    }
  }

  Future<void> _indexLocalMachineAudio() async {
    try {
      List<SongModel> matchingSongs = await _audioQuery.querySongs(
        sortType: SongSortType.TITLE,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
        ignoreCase: true,
      );

      setState(() {
        _allDeviceSongs = matchingSongs;
        _isLoadingTracks = false;
      });
    } catch (e) {
      setState(() {
        _isLoadingTracks = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error indexing storage: $e")),
      );
    }
  }

  // ====== SYSTEM CORE AUDIO LIFECYCLE CONTROLS ======
  Future<void> _initializeAndPlay(int targetIndex) async {
    if (targetIndex < 0 || targetIndex >= _allDeviceSongs.length) return;

    try {
      setState(() {
        _currentIndex = targetIndex;
        _currentPlayingSong = _allDeviceSongs[targetIndex];
      });

      await _audioPlayer.setAudioSource(AudioSource.file(_currentPlayingSong!.data));
      _audioPlayer.play();

      // Inflate or update the existing active Persistent Bottom Sheet
      _displayMediaControllerSheet();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Playback hardware error: $e")),
      );
    }
  }

  void _skipForward() {
    if (_allDeviceSongs.isEmpty) return;
    int nextIdx = _currentIndex + 1;
    if (nextIdx >= _allDeviceSongs.length) {
      nextIdx = 0; // Wrap around to top track
    }
    _initializeAndPlay(nextIdx);
  }

  void _skipBackward() {
    if (_allDeviceSongs.isEmpty) return;
    int prevIdx = _currentIndex - 1;
    if (prevIdx < 0) {
      prevIdx = _allDeviceSongs.length - 1; // Wrap around to end track
    }
    _initializeAndPlay(prevIdx);
  }

  void _toggleLoopMode() {
    setState(() {
      _isLoopingEnabled = !_isLoopingEnabled;
    });
    _audioPlayer.setLoopMode(_isLoopingEnabled ? LoopMode.one : LoopMode.off);

    // Request sheet state layout re-render pass
    if (_sheetController != null) {
      _sheetController!.setState!(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          "All Songs",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: _buildBodyHierarchy(),
    );
  }

  Widget _buildBodyHierarchy() {
    if (_isLoadingTracks) {
      return const Center(child: CircularProgressIndicator(color: MyColors.mainGreen));
    }

    if (!_hasStorageAccess) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.folder_off_rounded, size: 60, color: Colors.redAccent),
              const SizedBox(height: 16),
              const Text("Permission Required", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _checkStoragePermissions,
                style: ElevatedButton.styleFrom(backgroundColor: MyColors.mainGreen),
                child: const Text("Grant Storage Access", style: TextStyle(color: Colors.white)),
              )
            ],
          ),
        ),
      );
    }

    if (_allDeviceSongs.isEmpty) {
      return const Center(child: Text("No music files found.", style: TextStyle(color: Colors.white54)));
    }

    return ListView.builder(
      itemCount: _allDeviceSongs.length,
      padding: EdgeInsets.only(left: 16, right: 16, top: 8, bottom: _currentPlayingSong != null ? 140 : 16),
      itemBuilder: (context, index) {
        final SongModel song = _allDeviceSongs[index];
        final bool isActiveTrack = _currentPlayingSong?.id == song.id;

        return Card(
          color: isActiveTrack ? Colors.blueAccent.withOpacity(0.12) : Colors.white.withOpacity(0.04),
          margin: const EdgeInsets.only(bottom: 8),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: isActiveTrack ? Colors.blueAccent.withOpacity(0.3) : Colors.white.withOpacity(0.05)),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            leading: QueryArtworkWidget(
              id: song.id,
              type: ArtworkType.AUDIO,
              nullArtworkWidget: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isActiveTrack ? MyColors.mainGreen.withOpacity(0.2) : Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.music_note_rounded, color: isActiveTrack ? MyColors.mainGreen : MyColors.mainGreen, size: 24),
              ),
            ),
            title: Text(
              song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: isActiveTrack ? MyColors.mainGreen : Colors.white, fontWeight: FontWeight.w600, fontSize: 15),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4.0),
              child: Text(
                song.artist ?? "Unknown Artist",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ),
            trailing: Icon(
              isActiveTrack ? Icons.equalizer_rounded : Icons.play_arrow_rounded,
              color: isActiveTrack ? MyColors.mainGreen : Colors.white38,
            ),
            onTap: () => _initializeAndPlay(index),
          ),
        );
      },
    );
  }

  // ====== EXPANDED PERSISTENT BOTTOM SHEET CONTROLLER ======
  void _displayMediaControllerSheet() {
    // If the bottom sheet is already open, simply call state mutations instead of rebuilding the modal boundary
    if (_sheetController != null) {
      _sheetController!.setState!(() {});
      return;
    }

    _sheetController = Scaffold.of(context).showBottomSheet(
          (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A22),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.6),
                    blurRadius: 16,
                    spreadRadius: 4,
                    offset: const Offset(0, -2),
                  )
                ],
                border: Border.all(color: Colors.white.withOpacity(0.06), width: 1),
              ),
              padding: const EdgeInsets.only(top: 12, left: 20, right: 20, bottom: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Visual Drag Handle Notch
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white30,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Row Layer: Icon Display and Metadata Track Details
                  Row(
                    children: [
                      QueryArtworkWidget(
                        id: _currentPlayingSong!.id,
                        type: ArtworkType.AUDIO,
                        nullArtworkWidget: Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: MyColors.mainGreen.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.music_note_rounded, color: MyColors.mainGreen, size: 28),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _currentPlayingSong!.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _currentPlayingSong!.artist ?? "Unknown Artist",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white60, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Row Layer: Control Action Matrix (Previous, Play/Pause, Forward, Relay Loop)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      // RELAY / LOOP TOGGLE BUTTON
                      IconButton(
                        icon: Icon(
                          _isLoopingEnabled ? Icons.repeat_one_on_rounded : Icons.repeat_rounded,
                          color: _isLoopingEnabled ? MyColors.mainGreen : Colors.white38,
                          size: 26,
                        ),
                        onPressed: () {
                          setModalState(() {
                            _toggleLoopMode();
                          });
                        },
                      ),

                      // PREVIOUS TRACK BUTTON
                      IconButton(
                        icon: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 36),
                        onPressed: () {
                          _skipBackward();
                          setModalState(() {}); // Force update track artwork metadata indicators
                        },
                      ),

                      // STREAM CONTROL MATRIX: PLAY / PAUSE BUTTON
                      StreamBuilder<PlayerState>(
                        stream: _audioPlayer.playerStateStream,
                        builder: (context, snapshot) {
                          final engineState = snapshot.data;
                          final status = engineState?.processingState;
                          final isPlaying = engineState?.playing;

                          if (status == ProcessingState.loading || status == ProcessingState.buffering) {
                            return const SizedBox(
                              width: 52,
                              height: 52,
                              child: Padding(
                                padding: EdgeInsets.all(12.0),
                                child: CircularProgressIndicator(color: MyColors.mainGreen, strokeWidth: 3),
                              ),
                            );
                          }

                          return IconButton(
                            iconSize: 56,
                            padding: EdgeInsets.zero,
                            icon: Icon(
                              isPlaying == true ? Icons.pause_circle_filled_rounded : Icons.play_circle_filled_rounded,
                              color: MyColors.mainGreen,
                            ),
                            onPressed: () {
                              if (isPlaying == true) {
                                _audioPlayer.pause();
                              } else {
                                _audioPlayer.play();
                              }
                            },
                          );
                        },
                      ),

                      // FORWARD TRACK BUTTON
                      IconButton(
                        icon: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 36),
                        onPressed: () {
                          _skipForward();
                          setModalState(() {}); // Force update track artwork metadata indicators
                        },
                      ),

                      // DECORATIVE / EXPANSION ACTION SLIDE CAPABLE ICON
                      IconButton(
                        icon: const Icon(Icons.volume_up_rounded, color: Colors.white38, size: 24),
                        onPressed: () {
                          // Expansion area for extra settings like speaker output routings
                        },
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
      backgroundColor: Colors.transparent,
      elevation: 0,
    );

    // Clean up memory cache references if the user manually sweeps down the bottom sheet to close it
    _sheetController!.closed.then((_) {
      setState(() {
        _sheetController = null;
      });
    });
  }
}