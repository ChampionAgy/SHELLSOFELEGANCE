import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:just_audio/just_audio.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final OnAudioQuery _audioQuery = OnAudioQuery();
  final AudioPlayer _audioPlayer = AudioPlayer(); // Core media player instance

  bool _hasStorageAccess = false;
  bool _isLoadingTracks = true;
  List<SongModel> _allDeviceSongs = [];

  // Track the currently active song instance
  SongModel? _currentPlayingSong;

  @override
  void initState() {
    super.initState();
    _checkStoragePermissions();
  }

  @override
  void dispose() {
    _audioPlayer.dispose(); // Release system hardware resources cleanly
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
      _showSnack("Error fetching audio files: $e");
    }
  }

  // ====== SYSTEM AUDIO ACTION EXECUTION ======
  Future<void> _handleTrackSelection(SongModel selectedSong) async {
    try {
      setState(() {
        _currentPlayingSong = selectedSong;
      });

      // Pass the raw device file path securely into the playback engine
      await _audioPlayer.setAudioSource(AudioSource.file(selectedSong.data));
      _audioPlayer.play();
    } catch (e) {
      _showSnack("Cannot parse this track profile layout: $e");
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          "Local Storage Search",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      // Stack layers the persistent Mini Player float over the ListView boundary
      body: Stack(
        children: [
          _buildBodyHierarchy(),

          // Inject floating control panel over view elements
          if (_currentPlayingSong != null)
            Positioned(
              left: 12,
              right: 12,
              bottom: 16,
              child: _buildPersistentMiniPlayer(),
            ),
        ],
      ),
    );
  }

  Widget _buildBodyHierarchy() {
    if (_isLoadingTracks) {
      return const Center(child: CircularProgressIndicator(color: Colors.blueAccent));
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
                style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent),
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
      // Extra bottom padding ensures the last song list card isn't covered by the Mini Player
      padding: EdgeInsets.only(left: 16, right: 16, top: 8, bottom: _currentPlayingSong != null ? 100 : 16),
      itemBuilder: (context, index) {
        final SongModel song = _allDeviceSongs[index];
        final bool isSelected = _currentPlayingSong?.id == song.id;

        return Card(
          color: isSelected ? Colors.blueAccent.withOpacity(0.12) : Colors.white.withOpacity(0.04),
          margin: const EdgeInsets.only(bottom: 8),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: isSelected ? Colors.blueAccent.withOpacity(0.4) : Colors.white.withOpacity(0.05)),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),

            // --- START ICON WITH TITLE DESIGNATION ---
            leading: QueryArtworkWidget(
              id: song.id,
              type: ArtworkType.AUDIO,
              nullArtworkWidget: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isSelected ? Colors.blueAccent.withOpacity(0.2) : Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.music_note_rounded,
                  color: isSelected ? Colors.blueAccent : Colors.white54,
                  size: 24,
                ),
              ),
            ),

            title: Text(
              song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isSelected ? Colors.blueAccent : Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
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
              isSelected ? Icons.equalizer_rounded : Icons.play_arrow_rounded,
              color: isSelected ? Colors.blueAccent : Colors.white38,
            ),
            onTap: () => _handleTrackSelection(song),
          ),
        );
      },
    );
  }

  // ====== FLOATING INTERACTIVE OVERLAY PANEL ======
  Widget _buildPersistentMiniPlayer() {
    return Container(
      height: 72,
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E24),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.5),
            blurRadius: 12,
            offset: const Offset(0, 4),
          )
        ],
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          // Native Track Artwork representation
          QueryArtworkWidget(
            id: _currentPlayingSong!.id,
            type: ArtworkType.AUDIO,
            nullArtworkWidget: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.blueAccent.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.music_note_rounded, color: Colors.blueAccent),
            ),
          ),
          const SizedBox(width: 12),

          // Core Dynamic Meta Title readouts
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _currentPlayingSong!.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(
                  _currentPlayingSong!.artist ?? "Unknown Artist",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
              ],
            ),
          ),

          // StreamBuilder actively listens to state indicators directly inside the engine
          StreamBuilder<PlayerState>(
            stream: _audioPlayer.playerStateStream,
            builder: (context, snapshot) {
              final playerState = snapshot.data;
              final processingState = playerState?.processingState;
              final playing = playerState?.playing;

              if (processingState == ProcessingState.loading || processingState == ProcessingState.buffering) {
                return const Padding(
                  padding: EdgeInsets.all(12.0),
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(color: Colors.blueAccent, strokeWidth: 2.5),
                  ),
                );
              }

              return IconButton(
                icon: Icon(
                  playing == true ? Icons.pause_circle_filled_rounded : Icons.play_circle_filled_rounded,
                  size: 40,
                  color: Colors.blueAccent,
                ),
                onPressed: () {
                  if (playing == true) {
                    _audioPlayer.pause();
                  } else {
                    _audioPlayer.play();
                  }
                },
              );
            },
          ),
        ],
      ),
    );
  }
}