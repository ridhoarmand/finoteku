// Feature-scoped i18n strings for Account feature (EN/ID)
// Keep this file free of imports to avoid circular dependencies.

const Map<String, String> accountStringsEn = {
  'logout': 'Logout',
  'logout_title': 'Logout',
  'logout_confirm_message': 'Are you sure you want to logout?',
  'logout_failed': 'Logout failed: {0}',
  'save_changes': 'Save Changes',
  'saving': 'Saving...',
  'avatar_upload_permission_error':
      'Upload failed: Please check if the avatars bucket exists and has correct permissions in Supabase Dashboard',
  'avatar_upload_not_found_error':
      'Upload failed: The avatars bucket does not exist. Please create it in Supabase Dashboard',
  'avatar_upload_too_large_error':
      'Upload failed: Image file is too large. Please choose a smaller image',
  // Account screen
  'account_title': 'Account',
  'account_settings': 'Account Settings',
  'personal_info': 'Personal Information',
  'edit_profile': 'Edit Profile',
  'unknown_user': 'Unknown user',

  // Profile form
  'full_name': 'Full Name',
  'full_name_hint': 'Enter your full name',
  'full_name_required': 'Full name is required',
  'full_name_min_length': 'Full name must be at least 2 characters',
  'email_address': 'Email Address',
  'email_address_hint': 'Enter your email',
  'email_locked_note': 'Email cannot be changed. Contact support if needed.',
  'phone_number': 'Phone Number',
  'phone_number_hint': 'Enter your phone number',
  'phone_invalid': 'Please enter a valid phone number',
  'phone_too_short': 'Phone number must be at least 10 digits',
  'error_loading_user': 'Error loading user data',
  'profile_updated_successfully': 'Profile updated successfully',
  'error_saving_profile': 'Error saving profile',

  // Photo management
  'photo_tap_to_change': 'Tap to change photo',
  'photo_new_selected': 'New photo selected',
  'photo_select_title': 'Select Photo',
  'photo_camera': 'Camera',
  'photo_gallery': 'Gallery',
  'photo_remove': 'Remove Photo',
  'photo_permission_required':
      'Permission is required to access camera/gallery',

  // Account actions
  'change_password': 'Change Password',
  'change_password_sub': 'Update your account password',
  'delete_account': 'Delete Account',
  'delete_account_sub': 'Permanently delete your account',

  // Preferences
  'preferences': 'Preferences',
  'notifications': 'Notifications',
  'notifications_sub': 'Manage your notification preferences',
  'dark_mode': 'Theme',
  'dark_mode_sub': 'Light or dark, and accent colour',
  'language': 'Language',
  'language_sub': 'Change app language',
  'theme_settings': 'Theme Settings',
  'choose_theme': 'Choose Theme',
  'choose_theme_sub': 'Select your preferred appearance for the app',
  'accent_title': 'Accent colour',
  'accent_sub': 'The colour of buttons, the balance card and highlights',
  'accent_blue': 'Blue',
  'accent_green': 'Green',
  'accent_teal': 'Teal',
  'accent_purple': 'Purple',
  'accent_rose': 'Rose',
  'accent_terracotta': 'Terracotta',
  'accent_graphite': 'Graphite',
  'light_mode': 'Light Mode',
  'light_mode_sub': 'Clean and bright interface',
  'dark_mode_full': 'Dark Mode',
  'dark_mode_full_sub': 'Easy on the eyes in low light',
  'system_default': 'System Default',
  'system_default_sub': 'Follows your device settings',
  'language_settings': 'Language Settings',
  'select_language': 'Select Language',
  'english': 'English',
  'indonesian': 'Indonesian',

  // Support
  'support_section': 'Support',
  'help_faq': 'Help & FAQ',
  'help_faq_sub': 'Get help and support',
  'about': 'About',
  'about_sub': 'App version and information',
  'about_app_description':
      'Finoteku is a comprehensive personal finance management app designed to help you track expenses, manage budgets, and achieve your financial goals. Built with modern Flutter technology for a seamless cross-platform experience.',

  // Wallet & Categories section
  'wallet_categories_section': 'Wallet & Categories',

  // Change Password Screen
  'change_password_title': 'Change Password',
  'change_password_header': 'Change Password',
  'change_password_description':
      'Choose a new secure password for your account.',
  'current_password': 'Current Password',
  'current_password_required': 'Please enter your current password',
  'error_current_password_incorrect': 'Current password is incorrect',
  'new_password': 'New Password',
  'confirm_new_password': 'Confirm New Password',
  'change_password_button': 'Change Password',
  'password_changed_success': 'Password changed successfully!',
  'password_required': 'Please enter a new password',
  'password_min_length': 'Password must be at least 6 characters',
  'password_confirm_required': 'Please confirm your new password',
  'passwords_not_match': 'Passwords do not match',
  'security_tips': 'Security Tips',
  'security_tips_content':
      '• Use a password with at least 6 characters\n• Include uppercase, lowercase, numbers, and symbols\n• Don\'t reuse passwords from other accounts\n• Consider using a password manager',
  'password_error_too_short': 'Password should be at least 6 characters long.',
  'password_error_same':
      'New password should be different from the current password.',
  'password_error_network':
      'Network error. Please check your connection and try again.',
  'password_error_timeout': 'Request timeout. Please try again.',
  'password_error_generic': 'Failed to change password. Please try again.',

  // Delete Account Dialog
  'delete_account_title': 'Delete Account',
  'delete_permanent_action': 'Permanent Action',
  'delete_warning_message':
      'This action cannot be undone. All your data will be permanently deleted.',
  'delete_data_summary': 'Data to be deleted',
  'delete_wallets': 'Wallets',
  'delete_categories': 'Categories',
  'delete_transactions': 'Transactions',
  'delete_transfers': 'Transfers',
  'delete_account_label': 'Account',
  'delete_enter_password': 'Enter your password to confirm:',
  'delete_password_hint': 'Password',
  'delete_password_required': 'Password is required',
  'delete_cancel': 'Cancel',
  'delete_confirm_button': 'Delete Account',
  'delete_final_title': 'Final Confirmation',
  'delete_final_message':
      'Are you absolutely sure you want to delete your account? This action cannot be undone.',
  'delete_yes_delete': 'Yes, Delete',
  'delete_success': 'Account deleted successfully. You have been signed out.',
  'delete_error_incorrect_password': 'Incorrect password. Please try again.',
  'delete_error_failed': 'Failed to delete account. Please try again.',
  'faq_search_hint': 'Search questions...',
  'faq_see_more': 'See {count} more FAQs',
  'faq_no_results': 'No results found',
  'faq_no_results_hint': 'Try different keywords',
};

const Map<String, String> accountStringsId = {
  'logout': 'Keluar',
  'logout_title': 'Keluar',
  'logout_confirm_message': 'Apakah Anda yakin ingin keluar?',
  'logout_failed': 'Gagal keluar: {0}',
  'save_changes': 'Simpan Perubahan',
  'saving': 'Menyimpan...',
  'avatar_upload_permission_error':
      'Gagal mengunggah: Periksa apakah bucket avatar ada dan sudah memiliki izin di Supabase Dashboard',
  'avatar_upload_not_found_error':
      'Gagal mengunggah: Bucket avatar tidak ditemukan. Silakan buat di Supabase Dashboard',
  'avatar_upload_too_large_error':
      'Gagal mengunggah: Ukuran gambar terlalu besar. Pilih gambar yang lebih kecil',
  // Account screen
  'account_title': 'Akun',
  'account_settings': 'Pengaturan Akun',
  'personal_info': 'Informasi Pribadi',
  'edit_profile': 'Ubah Profil',
  'unknown_user': 'Pengguna tidak dikenal',

  // Profile form
  'full_name': 'Nama Lengkap',
  'full_name_hint': 'Masukkan nama lengkap Anda',
  'full_name_required': 'Nama lengkap wajib diisi',
  'full_name_min_length': 'Nama lengkap minimal 2 karakter',
  'email_address': 'Alamat Email',
  'email_address_hint': 'Masukkan email Anda',
  'email_locked_note': 'Email tidak dapat diubah. Hubungi bantuan jika perlu.',
  'phone_number': 'Nomor Telepon',
  'phone_number_hint': 'Masukkan nomor telepon Anda',
  'phone_invalid': 'Masukkan nomor telepon yang valid',
  'phone_too_short': 'Nomor telepon minimal 10 digit',
  'error_loading_user': 'Gagal memuat data pengguna',
  'profile_updated_successfully': 'Profil berhasil diperbarui',
  'error_saving_profile': 'Gagal menyimpan profil',

  // Photo management
  'photo_tap_to_change': 'Ketuk untuk mengubah foto',
  'photo_new_selected': 'Foto baru dipilih',
  'photo_select_title': 'Pilih Foto',
  'photo_camera': 'Kamera',
  'photo_gallery': 'Galeri',
  'photo_remove': 'Hapus Foto',
  'photo_permission_required': 'Izin diperlukan untuk mengakses kamera/galeri',

  // Account actions
  'change_password': 'Ganti Password',
  'change_password_sub': 'Perbarui password akun Anda',
  'delete_account': 'Hapus Akun',
  'delete_account_sub': 'Hapus akun Anda secara permanen',

  // Preferences
  'preferences': 'Preferensi',
  'notifications': 'Notifikasi',
  'notifications_sub': 'Atur preferensi notifikasi',
  'dark_mode': 'Tema',
  'dark_mode_sub': 'Terang atau gelap, dan warna aksen',
  'language': 'Bahasa',
  'language_sub': 'Ganti bahasa aplikasi',
  'theme_settings': 'Pengaturan Tema',
  'choose_theme': 'Pilih Tema',
  'choose_theme_sub': 'Pilih tampilan yang kamu sukai',
  'accent_title': 'Warna aksen',
  'accent_sub': 'Warna tombol, kartu saldo, dan sorotan',
  'accent_blue': 'Biru',
  'accent_green': 'Hijau',
  'accent_teal': 'Toska',
  'accent_purple': 'Ungu',
  'accent_rose': 'Mawar',
  'accent_terracotta': 'Terakota',
  'accent_graphite': 'Grafit',
  'light_mode': 'Mode Terang',
  'light_mode_sub': 'Tampilan cerah dan bersih',
  'dark_mode_full': 'Mode Gelap',
  'dark_mode_full_sub': 'Nyaman di kondisi minim cahaya',
  'system_default': 'Mengikuti Sistem',
  'system_default_sub': 'Mengikuti pengaturan perangkat',
  'language_settings': 'Pengaturan Bahasa',
  'select_language': 'Pilih Bahasa',
  'english': 'Inggris',
  'indonesian': 'Indonesia',

  // Support
  'support_section': 'Bantuan',
  'help_faq': 'Bantuan & FAQ',
  'help_faq_sub': 'Dapatkan bantuan dan dukungan',
  'about': 'Tentang',
  'about_sub': 'Versi aplikasi dan informasi',
  'about_app_description':
      'Finoteku adalah aplikasi manajemen keuangan pribadi yang komprehensif, dirancang untuk membantu Anda melacak pengeluaran, mengelola anggaran, dan mencapai tujuan finansial. Dibangun dengan teknologi Flutter modern untuk pengalaman lintas platform yang mulus.',

  // Wallet & Categories section
  'wallet_categories_section': 'Dompet & Kategori',

  // Change Password Screen
  'change_password_title': 'Ganti Password',
  'change_password_header': 'Ganti Password',
  'change_password_description':
      'Pilih password baru yang aman untuk akun Anda.',
  'current_password': 'Password Saat Ini',
  'current_password_required': 'Masukkan password saat ini',
  'error_current_password_incorrect': 'Password saat ini salah',
  'new_password': 'Password Baru',
  'confirm_new_password': 'Konfirmasi Password Baru',
  'change_password_button': 'Ganti Password',
  'password_changed_success': 'Password berhasil diubah!',
  'password_required': 'Masukkan password baru',
  'password_min_length': 'Password minimal 6 karakter',
  'password_confirm_required': 'Konfirmasi password baru Anda',
  'passwords_not_match': 'Password tidak cocok',
  'security_tips': 'Tips Keamanan',
  'security_tips_content':
      '• Gunakan password minimal 6 karakter\n• Kombinasikan huruf besar, kecil, angka, dan simbol\n• Jangan gunakan password yang sama di akun lain\n• Pertimbangkan menggunakan pengelola password',
  'password_error_too_short': 'Password minimal 6 karakter.',
  'password_error_same': 'Password baru harus berbeda dari password saat ini.',
  'password_error_network':
      'Kesalahan jaringan. Periksa koneksi Anda dan coba lagi.',
  'password_error_timeout': 'Waktu habis. Silakan coba lagi.',
  'password_error_generic': 'Gagal mengubah password. Silakan coba lagi.',

  // Delete Account Dialog
  'delete_account_title': 'Hapus Akun',
  'delete_permanent_action': 'Tindakan Permanen',
  'delete_warning_message':
      'Tindakan ini tidak dapat dibatalkan. Semua data Anda akan dihapus secara permanen.',
  'delete_data_summary': 'Data yang akan dihapus',
  'delete_wallets': 'Dompet',
  'delete_categories': 'Kategori',
  'delete_transactions': 'Transaksi',
  'delete_transfers': 'Transfer',
  'delete_account_label': 'Akun',
  'delete_enter_password': 'Masukkan password Anda untuk konfirmasi:',
  'delete_password_hint': 'Password',
  'delete_password_required': 'Password wajib diisi',
  'delete_cancel': 'Batal',
  'delete_confirm_button': 'Hapus Akun',
  'delete_final_title': 'Konfirmasi Akhir',
  'delete_final_message':
      'Apakah Anda benar-benar yakin ingin menghapus akun Anda? Tindakan ini tidak dapat dibatalkan.',
  'delete_yes_delete': 'Ya, Hapus',
  'delete_success': 'Akun berhasil dihapus. Anda telah keluar.',
  'delete_error_incorrect_password': 'Password salah. Silakan coba lagi.',
  'delete_error_failed': 'Gagal menghapus akun. Silakan coba lagi.',
  'faq_search_hint': 'Cari pertanyaan...',
  'faq_see_more': 'Lihat {count} FAQ lainnya',
  'faq_no_results': 'Tidak ada hasil ditemukan',
  'faq_no_results_hint': 'Coba gunakan kata kunci yang berbeda',
};
