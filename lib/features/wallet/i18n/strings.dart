typedef StrMap = Map<String, String>;

/// Wallet feature strings (English)
final StrMap walletStringsEn = {
  // Section & headings
  'manage_wallets': 'Manage Wallets',
  'wallet_quick_add': 'Record',
  'wallet_balance_30d': 'Balance, last 30 days',
  'wallet_bill_30d': 'Bill, last 30 days',
  'wallet_recurring': 'Recurring costs',
  'wallet_admin_hint': 'Monthly admin fee? Add it here: you get a reminder the day before and record it with one tap.',
  'wallet_recurring_hint': 'Subscriptions and bills paid from this wallet show here, with a reminder before each one.',
  'wallet_admin_name': 'Admin fee',
  'wallet_history': 'History',
  'wallet_no_history': 'No transactions in this wallet yet.',
  'wallet_view_list': 'Show as list',
  'wallet_view_stack': 'Show as stack',
  'manage_wallets_sub': 'Add, edit, or delete your wallets',

  // Empty state
  'wallet_no_wallets_title': 'No Wallets Yet',
  'wallet_no_wallets_sub': 'Create your first wallet to start\nmanaging your finances',

  // Errors
  'wallet_loading_error': 'Error loading wallets',
  'wallet_auth_error': 'Authentication Error',

  // Common labels
  'wallet_add': 'Add Wallet',
  'wallet_edit': 'Edit Wallet',
  'wallet_delete': 'Delete Wallet',
  'wallet_name_label': 'Wallet Name',
  'wallet_balance_label': 'Balance',
  'wallet_currency_label': 'Currency',
  'wallet_selected_icon': 'Selected Icon:',
  'wallet_select_icon': 'Select Icon',
  'wallet_select_icon_title': 'Select Wallet Icon',
  'wallet_use_default': 'Use Default',
  'wallet_name_required': 'Wallet name is required',
  'wallet_balance_required': 'Balance is required',
  'wallet_number_invalid': 'Please enter a valid number',
  'wallet_created_success': 'Wallet created successfully',
  'wallet_updated_success': 'Wallet updated successfully',
  'error_saving': 'Error saving wallet',

  // Visibility (is_active semantics)
  'wallet_visible': 'Visible',
  'wallet_hidden': 'Hidden',
  'wallet_hide': 'Hide',
  'wallet_unhide': 'Unhide',
  'wallet_now_visible': 'Wallet is now visible',
  'wallet_now_hidden': 'Wallet hidden',

  // Wallet selection
  'wallet_show_hidden': 'Show Hidden Wallets',
  'wallet_show_visible': 'Show Visible Wallets',
  'wallet_no_visible': 'No visible wallets',
  'wallet_no_hidden': 'No hidden wallets',
  'error_loading_wallets': 'Error loading wallets',
  'all_wallets': 'All Wallets',
  'select_wallet': 'Select Wallet',

  // Details
  'wallet_details_title': 'Wallet Details',
  'wallet_status_label': 'Status',
  'wallet_created_label': 'Created',
  'wallet_updated_label': 'Updated',
  'wallet_unknown': 'Unknown Wallet',

  // Delete confirm
  'wallet_delete_title': 'Delete Wallet',
  'wallet_delete_confirm_prefix': 'Are you sure you want to delete',
  'wallet_irreversible_action': 'This action cannot be undone.',
  'wallet_deleted': 'Wallet deleted',

  // Generic
  'close': 'Close',
  // Card look, type, credit card, target
  'wallet_type_label': 'Type',
  'wallet_type_cash': 'Cash',
  'wallet_type_bank': 'Bank',
  'wallet_type_ewallet': 'E-wallet',
  'wallet_type_credit': 'Credit card',
  'wallet_type_debt': 'Debt & loan',
  'wallet_color_label': 'Card colour',
  'wallet_color_auto': 'Auto',
  'wallet_bill': 'Bill',
  'wallet_limit_left': 'Limit left',
  'wallet_due_on': 'due on the {d}th',
  'wallet_credit_limit': 'Credit limit',
  'wallet_statement_day': 'Statement day',
  'wallet_due_day': 'Due day',
  'wallet_day_invalid': '1–31',
  'wallet_target': 'Savings target',
  'wallet_target_amount': 'Target amount',
  'wallet_target_date': 'Reach by (optional)',
  'wallet_target_reached': 'Target reached 🎉',
  'wallet_target_left': '{x} to go',
  'wallet_target_per_month': '{x}/month',
  'wallet_owed_total': 'Credit card bills',
};

/// Wallet feature strings (Indonesian)
final StrMap walletStringsId = {
  // Section & headings
  'manage_wallets': 'Kelola Dompet',
  'wallet_quick_add': 'Catat',
  'wallet_balance_30d': 'Saldo 30 hari terakhir',
  'wallet_bill_30d': 'Tagihan 30 hari terakhir',
  'wallet_recurring': 'Biaya rutin',
  'wallet_admin_hint':
      'Ada biaya admin bulanan? Tambahkan di sini: kamu diingatkan sehari sebelumnya dan mencatatnya cukup sekali ketuk.',
  'wallet_recurring_hint':
      'Langganan dan tagihan yang dibayar dari dompet ini muncul di sini, dengan pengingat sebelum jatuh tempo.',
  'wallet_admin_name': 'Biaya admin',
  'wallet_history': 'Riwayat',
  'wallet_no_history': 'Belum ada transaksi di dompet ini.',
  'wallet_view_list': 'Tampilkan sebagai daftar',
  'wallet_view_stack': 'Tampilkan bertumpuk',
  'manage_wallets_sub': 'Tambah, ubah, atau hapus dompet Anda',

  // Empty state
  'wallet_no_wallets_title': 'Belum Ada Dompet',
  'wallet_no_wallets_sub': 'Buat dompet pertama Anda untuk mulai\nmengelola keuangan',

  // Errors
  'wallet_loading_error': 'Gagal memuat dompet',
  'wallet_auth_error': 'Kesalahan Autentikasi',

  // Common labels
  'wallet_add': 'Tambah Dompet',
  'wallet_edit': 'Ubah Dompet',
  'wallet_delete': 'Hapus Dompet',
  'wallet_name_label': 'Nama Dompet',
  'wallet_balance_label': 'Saldo',
  'wallet_currency_label': 'Mata Uang',
  'wallet_selected_icon': 'Ikon Terpilih:',
  'wallet_select_icon': 'Pilih Ikon',
  'wallet_select_icon_title': 'Pilih Ikon Dompet',
  'wallet_use_default': 'Gunakan Default',
  'wallet_name_required': 'Nama dompet wajib diisi',
  'wallet_balance_required': 'Saldo wajib diisi',
  'wallet_number_invalid': 'Masukkan angka yang valid',
  'wallet_created_success': 'Dompet berhasil dibuat',
  'wallet_updated_success': 'Dompet berhasil diperbarui',
  'error_saving': 'Gagal menyimpan dompet',

  // Visibility (is_active semantics)
  'wallet_visible': 'Tampil',
  'wallet_hidden': 'Tersembunyi',
  'wallet_hide': 'Sembunyikan',
  'wallet_unhide': 'Tampilkan',
  'wallet_now_visible': 'Dompet sekarang ditampilkan',
  'wallet_now_hidden': 'Dompet disembunyikan',

  // Wallet selection
  'wallet_show_hidden': 'Tampilkan Dompet Tersembunyi',
  'wallet_show_visible': 'Tampilkan Dompet Terlihat',
  'wallet_no_visible': 'Tidak ada dompet terlihat',
  'wallet_no_hidden': 'Tidak ada dompet tersembunyi',
  'error_loading_wallets': 'Gagal memuat dompet',
  'all_wallets': 'Semua Dompet',
  'select_wallet': 'Pilih Dompet',

  // Details
  'wallet_details_title': 'Detail Dompet',
  'wallet_status_label': 'Status',
  'wallet_created_label': 'Dibuat',
  'wallet_updated_label': 'Diperbarui',
  'wallet_unknown': 'Dompet Tidak Dikenal',

  // Delete confirm
  'wallet_delete_title': 'Hapus Dompet',
  'wallet_delete_confirm_prefix': 'Apakah Anda yakin ingin menghapus',
  'wallet_irreversible_action': 'Tindakan ini tidak dapat dibatalkan.',
  'wallet_deleted': 'Dompet dihapus',

  // Generic
  'close': 'Tutup',
  // Tampilan kartu, jenis, kartu kredit, target
  'wallet_type_label': 'Jenis',
  'wallet_type_cash': 'Tunai',
  'wallet_type_bank': 'Bank',
  'wallet_type_ewallet': 'E-wallet',
  'wallet_type_credit': 'Kartu kredit',
  'wallet_type_debt': 'Utang-piutang',
  'wallet_color_label': 'Warna kartu',
  'wallet_color_auto': 'Otomatis',
  'wallet_bill': 'Tagihan',
  'wallet_limit_left': 'Sisa limit',
  'wallet_due_on': 'jatuh tempo tgl {d}',
  'wallet_credit_limit': 'Limit kartu',
  'wallet_statement_day': 'Tgl cetak tagihan',
  'wallet_due_day': 'Tgl jatuh tempo',
  'wallet_day_invalid': '1–31',
  'wallet_target': 'Target tabungan',
  'wallet_target_amount': 'Jumlah target',
  'wallet_target_date': 'Tercapai pada (opsional)',
  'wallet_target_reached': 'Target tercapai 🎉',
  'wallet_target_left': '{x} lagi',
  'wallet_target_per_month': '{x}/bulan',
  'wallet_owed_total': 'Tagihan kartu kredit',
};
