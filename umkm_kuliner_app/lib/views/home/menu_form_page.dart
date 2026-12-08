import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/category_model.dart';
import '../../models/menu_model.dart';
import '../../services/api_service.dart';

class MenuFormPage extends StatefulWidget {
  const MenuFormPage({super.key, this.menu});

  final Menu? menu;

  @override
  State<MenuFormPage> createState() => _MenuFormPageState();
}

class _MenuFormPageState extends State<MenuFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _imagePicker = ImagePicker();
  List<Category> _categories = [];
  int? _selectedCategoryId;
  File? _imageFile;
  bool _isLoadingCategories = true;
  bool _isSaving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    final menu = widget.menu;
    if (menu != null) {
      _nameController.text = menu.name;
      _descriptionController.text = menu.description;
      _priceController.text = menu.price.toString();
    }
    _loadCategories();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    try {
      final categories = (await ApiService.getCategories())
          .map((item) => Category.fromJson(item as Map<String, dynamic>))
          .toList();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        if (categories.any((item) => item.id == widget.menu?.categoryId)) {
          _selectedCategoryId = widget.menu!.categoryId;
        } else if (categories.isNotEmpty) {
          _selectedCategoryId = categories.first.id;
        }
        _isLoadingCategories = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingCategories = false;
        _loadError = 'Gagal memuat kategori: $error';
      });
    }
  }

  Future<void> _pickImage() async {
    try {
      final pickedImage = await _imagePicker.pickImage(
        source: ImageSource.gallery,
      );
      if (!mounted || pickedImage == null) return;
      setState(() {
        _imageFile = File(pickedImage.path);
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal memilih foto: $error')));
    }
  }

  Future<void> _saveMenu() async {
    if (!_formKey.currentState!.validate() || _selectedCategoryId == null) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final menu = widget.menu;
      final response = menu == null
          ? await ApiService.createMenu(
              name: _nameController.text.trim(),
              description: _descriptionController.text.trim(),
              price: int.parse(_priceController.text.trim()),
              categoryId: _selectedCategoryId!,
              imageFile: _imageFile,
            )
          : await ApiService.updateMenu(
              id: menu.id,
              name: _nameController.text.trim(),
              description: _descriptionController.text.trim(),
              price: int.parse(_priceController.text.trim()),
              categoryId: _selectedCategoryId!,
              imageFile: _imageFile,
            );

      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });
      if (response['statusCode'] == (menu == null ? 201 : 200)) {
        Navigator.pop(context, true);
      } else {
        final body = response['body'] as Map<String, dynamic>;
        final message =
            body['message'] ?? body['error'] ?? 'Gagal menyimpan menu.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message.toString())));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal menyimpan menu: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final existingImageUrl = widget.menu?.imageUrl ?? '';
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.menu == null ? 'Tambah Menu' : 'Edit Menu'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: _isLoadingCategories
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_loadError!, textAlign: TextAlign.center),
              ),
            )
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  GestureDetector(
                    onTap: _isSaving ? null : _pickImage,
                    child: Container(
                      height: 190,
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        borderRadius: BorderRadius.circular(14),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _imageFile != null
                          ? Image.file(_imageFile!, fit: BoxFit.cover)
                          : existingImageUrl.isNotEmpty
                          ? Image.network(
                              existingImageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  const _ImagePlaceholder(),
                            )
                          : const _ImagePlaceholder(),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _isSaving ? null : _pickImage,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(
                      _imageFile == null ? 'Pilih foto menu' : 'Ganti foto',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Nama menu',
                      border: OutlineInputBorder(),
                    ),
                    textCapitalization: TextCapitalization.words,
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Nama menu wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _descriptionController,
                    decoration: const InputDecoration(
                      labelText: 'Deskripsi',
                      border: OutlineInputBorder(),
                    ),
                    minLines: 2,
                    maxLines: 4,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _priceController,
                    decoration: const InputDecoration(
                      labelText: 'Harga (Rp)',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      final price = int.tryParse(value?.trim() ?? '');
                      if (price == null || price < 0) {
                        return 'Masukkan harga yang valid';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<int>(
                    initialValue: _selectedCategoryId,
                    decoration: const InputDecoration(
                      labelText: 'Kategori',
                      border: OutlineInputBorder(),
                    ),
                    items: _categories
                        .map(
                          (category) => DropdownMenuItem<int>(
                            value: category.id,
                            child: Text(category.name),
                          ),
                        )
                        .toList(),
                    onChanged: _isSaving
                        ? null
                        : (value) => setState(() {
                            _selectedCategoryId = value;
                          }),
                    validator: (value) =>
                        value == null ? 'Pilih kategori menu' : null,
                  ),
                  if (_categories.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Belum ada kategori. Tambahkan kategori terlebih dahulu.',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _isSaving || _categories.isEmpty
                          ? null
                          : _saveMenu,
                      child: _isSaving
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Simpan Menu'),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.add_a_photo_outlined, size: 40, color: Colors.grey),
          SizedBox(height: 8),
          Text('Foto menu (opsional)', style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }
}
