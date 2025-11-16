import 'package:excel/excel.dart';
import 'package:universal_html/html.dart' as html;

class ExcelExportService {
  static Future<void> exportRekapToExcel(
    Map<String, Map<String, dynamic>> rekapData,
    String kelasNama,
    String periodeNama,
  ) async {
    try {
      var excel = Excel.createExcel();
      excel.rename('Sheet1', 'Rekap Absensi');
      Sheet sheet = excel['Rekap Absensi'];

      final cleanKelasNama =
          kelasNama.replaceAll('Text("', '').replaceAll('")', '');
      final cleanPeriodeNama =
          periodeNama.replaceAll('Text("', '').replaceAll('")', '');

      // Judul (tanpa style)
      sheet.merge(
        CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
        CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: 0),
      );

      sheet.cell(CellIndex.indexByString("A1")).value =
          TextCellValue("REKAPITULASI KEHADIRAN SISWA - $cleanKelasNama");

      sheet.merge(
        CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1),
        CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: 1),
      );

      sheet.cell(CellIndex.indexByString("A2")).value =
          TextCellValue("Periode: $cleanPeriodeNama");

      // Header tabel
      final List<String> headers = [
        "NIS",
        "Nama Siswa",
        "Hadir",
        "Telat",
        "Sakit/Izin",
        "Alpha",
        "Kehadiran (%)"
      ];

      for (int i = 0; i < headers.length; i++) {
        sheet
            .cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 3))
            .value = TextCellValue(headers[i]);
      }

      // Isi data
      final sortedNis = rekapData.keys.toList()..sort();
      int currentRow = 4;

      for (String nis in sortedNis) {
        final data = rekapData[nis]!;

        sheet.cell(CellIndex.indexByString("A$currentRow")).value =
            TextCellValue(nis);

        sheet.cell(CellIndex.indexByString("B$currentRow")).value =
            TextCellValue(data['nama']);

        sheet.cell(CellIndex.indexByString("C$currentRow")).value =
            IntCellValue(data['hadir']);

        sheet.cell(CellIndex.indexByString("D$currentRow")).value =
            IntCellValue(data['telat']);

        sheet.cell(CellIndex.indexByString("E$currentRow")).value =
            IntCellValue(data['sakitIzin']);

        sheet.cell(CellIndex.indexByString("F$currentRow")).value =
            IntCellValue(data['alpha']);

        sheet.cell(CellIndex.indexByString("G$currentRow")).value =
            TextCellValue("${data['persentase']}%");

        currentRow++;
      }

      // Save file
      final bytes = excel.save();
      if (bytes == null) throw Exception("Gagal menyimpan file Excel.");

      final fileName =
          "Rekap_Absensi_${cleanKelasNama.replaceAll(' ', '_')}_${cleanPeriodeNama.replaceAll(' ', '_')}.xlsx";

      final blob = html.Blob(
        [bytes],
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );

      final url = html.Url.createObjectUrlFromBlob(blob);

      final anchor = html.AnchorElement(href: url)
        ..setAttribute("download", fileName)
        ..click();

      html.Url.revokeObjectUrl(url);
    } catch (e) {
      throw Exception("Gagal membuat file Excel: $e");
    }
  }
}
