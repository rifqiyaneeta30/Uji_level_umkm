import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/api_service.dart';
import '../auth/login_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  File? _imageFile;
  String? _profilePictureUrl;
  bool _isLoading = false;
  String _username = 'Pengguna';
  String _email = '';
  String _role = 'customer';
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadProfilePicture();
    _loadUserDetails();
  }

  Future<void> _loadUserDetails() async {
    final savedDetails = await ApiService.getSavedUserDetails();
    if (mounted) {
      setState(() {
        _username = savedDetails['username']!.isEmpty
            ? 'Pengguna'
            : savedDetails['username']!;
        _email = savedDetails['email']!;
        _role = savedDetails['role']!;
      });
    }

    try {
      final user = await ApiService.getCurrentUserProfile();
      if (!mounted) return;
      setState(() {
        _username = user['username']?.toString() ?? _username;
        _email = user['email']?.toString() ?? _email;
        _role = user['role']?.toString() ?? _role;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Profil memakai data tersimpan: $error')),
      );
    }
  }

  Future<void> _loadProfilePicture() async {
    final imageUrl = await ApiService.getProfilePictureUrl();
    if (!mounted) return;

    setState(() {
      _profilePictureUrl = imageUrl;
    });
  }

  Future<void> _pickImage() async {
    final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
    if (!mounted || pickedFile == null) return;

    setState(() {
      _imageFile = File(pickedFile.path);
    });
    await _uploadPhoto();
  }

  Future<void> _uploadPhoto() async {
    if (_imageFile == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await ApiService.uploadProfilePhoto(_imageFile!);
      if (!mounted) return;

      final succeeded = response['statusCode'] == 200;
      setState(() {
        _isLoading = false;
        if (succeeded) {
          _profilePictureUrl =
              response['body']['profile_picture_url'] as String?;
          _imageFile = null;
        } else {
          _imageFile = null;
        }
      });

      if (succeeded) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto profil berhasil diubah')),
        );
      } else {
        final message =
            response['body']['message'] ??
            response['body']['error'] ??
            'Gagal upload foto!';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message.toString())));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _imageFile = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengunggah foto profil: $error')),
      );
    }
  }

  Future<void> _logout() async {
    await ApiService.logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute<void>(builder: (context) => const LoginPage()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil Saya'),
        backgroundColor: Colors.blue,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(bottom: 30, top: 20),
              decoration: const BoxDecoration(
                color: Color.fromARGB(255, 61, 120, 215),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(30),
                  bottomRight: Radius.circular(30),
                ),
              ),
              child: Column(
                children: [
                  GestureDetector(
                    onTap: _isLoading ? null : _pickImage,
                    child: Stack(
                      children: [
                        CircleAvatar(
                          radius: 50,
                          backgroundColor: Colors.white,
                          backgroundImage: _imageFile != null
                              ? FileImage(_imageFile!) as ImageProvider
                              : _profilePictureUrl != null
                              ? NetworkImage(_profilePictureUrl!)
                                    as ImageProvider
                              : null,
                          child:
                              _imageFile == null &&
                                  (_profilePictureUrl == null ||
                                      _profilePictureUrl!.isEmpty)
                              ? const Icon(
                                  Icons.person,
                                  size: 50,
                                  color: Colors.blueGrey,
                                )
                              : null,
                        ),
                        if (_isLoading)
                          const Positioned.fill(
                            child: CircularProgressIndicator(
                              color: Colors.blue,
                            ),
                          ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: CircleAvatar(
                            radius: 18,
                            backgroundColor: Colors.white,
                            child: Icon(
                              Icons.camera_alt,
                              color: const Color.fromARGB(255, 26, 51, 216),
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '$_username (${_role == 'admin' ? 'Admin' : 'Customer'})',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (_email.isNotEmpty)
                    Text(
                      _email,
                      style: const TextStyle(
                        fontSize: 16,
                        color: Colors.white70,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.history, color: Colors.blue),
                    title: const Text('Riwayat Pesanan'),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    onTap: () {},
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.settings, color: Colors.blue),
                    title: const Text('Pengaturan Akun'),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    onTap: () {},
                  ),
                  const Divider(),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.logout, color: Colors.white),
                      label: const Text(
                        'Keluar (Logout)',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      onPressed: _logout,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
