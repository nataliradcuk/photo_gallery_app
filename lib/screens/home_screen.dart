import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/permission_service.dart';
import 'photo_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ImagePicker _picker = ImagePicker();
  final PermissionService _permissionService = PermissionService();
  
  List<String> _imagePaths = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadPathsList();
  }

  Future<void> _loadPathsList() async {
    setState(() => _isLoading = true);
    final prefs = await SharedPreferences.getInstance();
    final paths = prefs.getStringList('image_paths') ?? [];
    
    List<String> validPaths = [];
    for (String path in paths) {
      if (await File(path).exists()) {
        validPaths.add(path);
      }
    }
    
    setState(() {
      _imagePaths = validPaths;
      _isLoading = false;
    });
    
    if (paths.length != validPaths.length) {
      _savePathsList(); 
    }
  }

  Future<void> _savePathsList() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('image_paths', _imagePaths);
  }

  Future<String> _saveImageLocally(XFile image) async {
    final directory = await getApplicationDocumentsDirectory();
    final photosDir = Directory('${directory.path}/photos');
    
    if (!await photosDir.exists()) {
      await photosDir.create(recursive: true);
    }

    final fileName = 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final filePath = '${photosDir.path}/$fileName';

    await File(image.path).copy(filePath);
    return filePath;
  }

  Future<void> _pickImageFromCamera() async {
       if (!Platform.isMacOS) {
      final permission = await _permissionService.requestCameraPermission();

      if (!permission.isGranted) {
        if (permission.isPermanentlyDenied) _showSettingsDialog('камери');
        return;
      }
    }

    setState(() => _isLoading = true);
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (image != null) {
        final savedPath = await _saveImageLocally(image);
        setState(() => _imagePaths.add(savedPath));
        await _savePathsList();
      }
    } catch (e) {
      _showErrorSnackBar('Помилка камери: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }
  Future<void> _pickImageFromGallery() async {
      if (!Platform.isMacOS) {
      final permission = await _permissionService.requestGalleryPermission();

      if (!permission.isGranted) {
        if (permission.isPermanentlyDenied) _showSettingsDialog('галереї');
        return;
      }
    }

    setState(() => _isLoading = true);
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (image != null) {
        final savedPath = await _saveImageLocally(image);
        setState(() => _imagePaths.add(savedPath));
        await _savePathsList();
      }
    } catch (e) {
      _showErrorSnackBar('Помилка галереї: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }
  Future<void> _deletePhoto(int index) async {
    final imagePath = _imagePaths[index];

    try {
      final file = File(imagePath);
      if (await file.exists()) {
        await file.delete();
      }

      setState(() => _imagePaths.removeAt(index));
      await _savePathsList();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Фото видалено')),
      );
    } catch (e) {
      _showErrorSnackBar('Помилка видалення: $e');
    }
  }

  void _showImageSourceBottomSheet() {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Камера'),
              onTap: () {
                Navigator.pop(context);
                _pickImageFromCamera();
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Галерея'),
              onTap: () {
                Navigator.pop(context);
                _pickImageFromGallery();
              },
            ),
            ListTile(
              leading: const Icon(Icons.cancel),
              title: const Text('Скасувати'),
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  void _showSettingsDialog(String type) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Немає дозволу'),
        content: Text('Доступ до $type заборонено. Будь ласка, увімкніть його в налаштуваннях.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Скасувати'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _permissionService.openSettings();
            },
            child: const Text('Налаштування'),
          ),
        ],
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Photos'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_a_photo),
            onPressed: _showImageSourceBottomSheet,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _imagePaths.isEmpty
              ? _buildEmptyState()
              : _buildGridView(),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.photo_library_outlined, size: 100, color: Colors.grey),
          const SizedBox(height: 16),
          Text(
            'Немає фотографій',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'Натисніть + щоб додати фото',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _buildGridView() {
    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: _imagePaths.length,
      itemBuilder: (context, index) {
        final imagePath = _imagePaths[index];

        return GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => PhotoDetailScreen(
                  imagePath: imagePath,
                  index: index,
                  onDelete: () => _deletePhoto(index),
                ),
              ),
            );
          },
          child: Hero(
            tag: 'photo_$index',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(
                File(imagePath),
                fit: BoxFit.cover,
              ),
            ),
          ),
        );
      },
    );
  }
}