import 'package:flutter/material.dart';
import 'package:admin_portal_absensi/constants/app_constants.dart';

// File utilitas baru untuk membuat daftar dropdown
class DropdownHelper {
  // Membuat daftar dropdown Tahun
  static List<DropdownMenuItem<String>> getTahunDropdownItems() {
    int currentYear = DateTime.now().year;
    List<DropdownMenuItem<String>> items = [];
    for (int year = currentYear; year >= 2023; year--) {
      items.add(DropdownMenuItem(
        value: year.toString(),
        child: Text(year.toString()),
      ));
    }
    return items;
  }

  // Membuat daftar dropdown Bulan
  static List<DropdownMenuItem<String>> getBulanDropdownItems() {
    const Map<String, String> namaBulan = {
      "01": "Januari",
      "02": "Februari",
      "03": "Maret",
      "04": "April",
      "05": "Mei",
      "06": "Juni",
      "07": "Juli",
      "08": "Agustus",
      "09": "September",
      "10": "Oktober",
      "11": "November",
      "12": "Desember"
    };

    return namaBulan.entries.map((entry) {
      return DropdownMenuItem(
        value: entry.key, // value: "01", "02", ...
        child: Text(entry.value), // child: "Januari", ...
      );
    }).toList();
  }

  // Membuat daftar dropdown Kelas
  static List<DropdownMenuItem<String>> getKelasDropdownItems() {
    // Gunakan AppConstants
    return AppConstants.masterKelasList.map((kelas) {
      return DropdownMenuItem(
        value: kelas,
        child: Text(kelas.replaceAll('_', ' ')), // "XI_AP_1" -> "XI AP 1"
      );
    }).toList();
  }
}
