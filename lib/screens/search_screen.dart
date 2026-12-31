// ignore_for_file: avoid_print

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/app_background_slot.dart';
import '../widgets/screen_background.dart';
import '../providers/search_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import 'pdf_viewer_screen.dart';
import 'upload_drawings_screen.dart';
import 'update_drawing_screen.dart';
import 'delete_drawing_screen.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _performSearch() {
    final query = _searchController.text;
    ref.read(searchProvider.notifier).performSearch(query);
  }

  void _handleMenuSelection(String choice) async {
    switch (choice) {
      case 'upload':
        final result = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const UploadDrawingsScreen(),
          ),
        );
        // If drawings were uploaded successfully, refresh the current search to show new results
        if (result == true && _searchController.text.isNotEmpty) {
          _performSearch();
        }
        break;
      case 'update':
        final result = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const UpdateDrawingScreen(),
          ),
        );
        // If a drawing was updated successfully, refresh the current search
        if (result == true && _searchController.text.isNotEmpty) {
          _performSearch();
        }
        break;      case 'delete':
        final result = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const DeleteDrawingScreen(),
          ),
        );
        // If a drawing was deleted successfully, refresh the current search
        if (result == true && _searchController.text.isNotEmpty) {
          _performSearch();
        }
        break;      case 'delete':
        final result = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const DeleteDrawingScreen(),
          ),
        );
        // If a drawing was deleted successfully, refresh the current search
        if (result == true && _searchController.text.isNotEmpty) {
          _performSearch();
        }
        break;
      case 'refresh':
        // Refresh the current search if there is one
        if (_searchController.text.isNotEmpty) {
          _performSearch();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Enter a search term and perform a search first'),
              duration: Duration(seconds: 2),
            ),
          );
        }
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final searchState = ref.watch(searchProvider);

    return Scaffold(
      appBar: AppBar(
        title: const TlcAppBarTitle('TLC DRAWINGS SEARCH APP'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.menu_rounded),
            tooltip: 'Menu',
            onSelected: _handleMenuSelection,
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              const PopupMenuItem<String>(
                value: 'upload',
                child: Row(
                  children: [
                    Icon(Icons.upload_file, color: AppColors.muted),
                    SizedBox(width: 12),
                    Text('Upload Drawings'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'update',
                child: Row(
                  children: [
                    Icon(Icons.swap_horiz, color: AppColors.muted),
                    SizedBox(width: 12),
                    Text('Update Drawings'),
                  ],
                ),
              ),              const PopupMenuItem<String>(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_forever, color: AppColors.error),
                    SizedBox(width: 12),
                    Text('Delete Drawings', style: TextStyle(color: AppColors.error)),
                  ],
                ),

              ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'refresh',
                child: Row(
                  children: [
                    Icon(Icons.refresh, color: AppColors.muted),
                    SizedBox(width: 12),
                    Text('Refresh'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: ScreenBackground(
        slot: AppBackgroundSlot.drawing,
        child: ScreenContentPanel(
          child: Column(
            children: [
              AppSearchField(
                controller: _searchController,
                hintText: 'Nhập từ khóa tìm bản vẽ...',
                onSubmitted: (value) => _performSearch(),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _performSearch,
                child: const Text('Tìm Kiếm'),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: searchState.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : searchState.error != null
                        ? AppStateMessage(
                            message: 'Lỗi: ${searchState.error}',
                            icon: Icons.error_outline_rounded,
                            isError: true,
                          )
                        : searchState.results.isEmpty
                            ? const AppStateMessage(
                                message: 'Chưa có kết quả. Hãy tìm kiếm!',
                                icon: Icons.search_off_rounded,
                              )
                            : ListView.builder(
                                itemCount: searchState.results.length,
                                itemBuilder: (context, index) {
                                  final result = searchState.results[index];
                                  print('UI rendering - Filename: ${result.filename}, ThumbnailURL: ${result.thumbnailUrl}');
                                  return Card(
                                    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      hoverColor: AppColors.brand.withValues(alpha: 0.04),
                                      onTap: () async {
                                        if (result.url.isEmpty) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('URL PDF không hợp lệ!')),
                                          );
                                          return;
                                        }
                                        // Navigate immediately without waiting
                                        await Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => PdfViewerScreen(
                                              pdfUrl: result.url,
                                              filename: result.filename,
                                            ),
                                          ),
                                        );
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.all(12.0),
                                        child: Row(
                                          children: [
                                            SizedBox(
                                              width: 50,
                                              height: 50,
                                              child: result.thumbnailUrl != null && result.thumbnailUrl!.isNotEmpty
                                                  ? ClipRRect(
                                                      borderRadius: BorderRadius.circular(AppRadius.dense),
                                                      child: Image.network(
                                                        result.thumbnailUrl!,
                                                        width: 50,
                                                        height: 50,
                                                        fit: BoxFit.cover,
                                                        errorBuilder: (context, error, stackTrace) {
                                                          print('Error loading thumbnail: $error');
                                                          print('Thumbnail URL was: ${result.thumbnailUrl}');
                                                          return Container(
                                                            decoration: BoxDecoration(
                                                              color: AppColors.placeholder,
                                                              borderRadius: BorderRadius.circular(AppRadius.dense),
                                                            ),
                                                            child: const Icon(
                                                              Icons.picture_as_pdf,
                                                              color: AppColors.brand,
                                                              size: 30,
                                                            ),
                                                          );
                                                        },
                                                        loadingBuilder: (context, child, loadingProgress) {
                                                          if (loadingProgress == null) {
                                                            print('Thumbnail loaded successfully: ${result.thumbnailUrl}');
                                                            return child;
                                                          }
                                                          return Container(
                                                            decoration: BoxDecoration(
                                                              color: AppColors.placeholder,
                                                              borderRadius: BorderRadius.circular(AppRadius.dense),
                                                            ),
                                                            child: const Center(
                                                              child: SizedBox(
                                                                width: 20,
                                                                height: 20,
                                                                child: CircularProgressIndicator(strokeWidth: 2),
                                                              ),
                                                            ),
                                                          );
                                                        },
                                                      ),
                                                    )
                                                  : Container(
                                                      decoration: BoxDecoration(
                                                        color: AppColors.placeholder,
                                                        borderRadius: BorderRadius.circular(AppRadius.dense),
                                                      ),
                                                      child: const Icon(
                                                        Icons.picture_as_pdf,
                                                        color: AppColors.brand,
                                                        size: 30,
                                                      ),
                                                    ),
                                            ),
                                            const SizedBox(width: 16),
                                            Expanded(
                                              child: Text(
                                                result.filename,
                                                style: const TextStyle(fontSize: 16),
                                              ),
                                            ),
                                            const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: AppColors.muted),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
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