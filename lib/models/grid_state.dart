import 'package:flutter/material.dart';
import 'cell_data.dart';

class GridState extends ChangeNotifier {
  List<List<CellData>> cells = [
    [CellData()]
  ];

  // Bourse à retenue sur le côté (une seule retenue à la fois)
  String sideCarry = '';

  int get rows => cells.length;
  int get cols => cells.isNotEmpty ? cells[0].length : 0;

  static const Color unitColor = Color(0xFF2563EB); // Bleu
  static const Color tenColor = Color(0xFFDC2626); // Rouge
  static const Color hundredColor = Color(0xFF16A34A); // Vert
  static const Color thousandColor = Color(0xFFEAB308); // Jaune
  static const Color defaultColor = Colors.black; // Noir

  void updateCell(int row, int col, String value) {
    cells[row][col].text = value;

    if (value.isNotEmpty) {
      // ── Expansion uniquement quand on écrit ──
      if (row == 0) {
        cells.insert(0, List.generate(cols, (_) => CellData()));
        row++;
      }
      if (row == rows - 1) {
        cells.add(List.generate(cols, (_) => CellData()));
      }
      if (col == 0) {
        for (var r in cells) {
          r.insert(0, CellData());
        }
        col++;
      }
      if (col == cols - 1) {
        for (var r in cells) {
          r.add(CellData());
        }
      }
    } else {
      // ── Rétractation uniquement quand on efface ──
      _shrinkEmptyEdges();
    }

    notifyListeners();
  }

  void clearLineRow(int row) {
    if (row < 0 || row >= rows) return;
    for (final cell in cells[row]) {
      if (cell.isLine) {
        cell.text = '';
      }
    }
    _shrinkEmptyEdges();
    notifyListeners();
  }

  void updateCarry(int row, int col, bool isLeft, String value) {
    if (isLeft) {
      cells[row][col].topLeftCarry = value;
    } else {
      cells[row][col].topRightCarry = value;
    }
    notifyListeners();
  }

  void updateSideCarry(String value) {
    sideCarry = value;
    notifyListeners();
  }

  void _shrinkEmptyEdges() {
    while (rows > 1 && _isRowEmpty(0) && _isRowEmpty(1)) {
      cells.removeAt(0);
    }
    while (rows > 1 && _isRowEmpty(rows - 1) && _isRowEmpty(rows - 2)) {
      cells.removeLast();
    }
    while (cols > 1 && _isColEmpty(0) && _isColEmpty(1)) {
      for (var r in cells) {
        r.removeAt(0);
      }
    }
    while (cols > 1 && _isColEmpty(cols - 1) && _isColEmpty(cols - 2)) {
      for (var r in cells) {
        r.removeLast();
      }
    }
  }

  bool _isDigitCell(CellData cell) {
    final v = cell.valueForVerification.trim();
    return v.length == 1 && v.codeUnitAt(0) >= 48 && v.codeUnitAt(0) <= 57;
  }

  bool _isNumberPart(CellData cell) {
    final v = cell.valueForVerification.trim();
    return _isDigitCell(cell) || v == ',';
  }

  /// Retourne le rang de position du chiffre :
  /// 0 = unités, 1 = dizaines, 2 = centaines, 3 = milliers,
  /// null = tout le reste (décimales, >= 10 000, symboles, vide).
  int? getPlaceValueRank(int row, int col) {
    if (row < 0 || row >= rows || col < 0 || col >= cols) return null;
    final cell = cells[row][col];
    if (!_isDigitCell(cell)) return null;

    int startCol = col;
    while (startCol > 0 && _isNumberPart(cells[row][startCol - 1])) {
      startCol--;
    }
    int endCol = col;
    while (endCol < cols - 1 && _isNumberPart(cells[row][endCol + 1])) {
      endCol++;
    }

    int commaCol = -1;
    for (int c = startCol; c <= endCol; c++) {
      if (cells[row][c].valueForVerification.trim() == ',') {
        commaCol = c;
        break;
      }
    }

    final int unitCol = commaCol != -1 ? commaCol - 1 : endCol;
    final int rank = unitCol - col;
    if (rank < 0 || rank > 3) return null;
    return rank;
  }

  Color getCellColor(int row, int col) {
    switch (getPlaceValueRank(row, col)) {
      case 0:
        return unitColor;
      case 1:
        return tenColor;
      case 2:
        return hundredColor;
      case 3:
        return thousandColor;
      default:
        return defaultColor;
    }
  }

  // Arrêt dès le premier non-vide pour être plus rapide
  bool _isRowEmpty(int r) {
    for (final cell in cells[r]) {
      if (cell.text.isNotEmpty ||
          cell.topLeftCarry.isNotEmpty ||
          cell.topRightCarry.isNotEmpty) {
        return false;
      }
    }
    return true;
  }

  bool _isColEmpty(int c) {
    for (final row in cells) {
      final cell = row[c];
      if (cell.text.isNotEmpty ||
          cell.topLeftCarry.isNotEmpty ||
          cell.topRightCarry.isNotEmpty) {
        return false;
      }
    }
    return true;
  }

  bool get isEmpty {
    if (sideCarry.isNotEmpty) return false;
    for (final row in cells) {
      for (final cell in row) {
        if (cell.text.isNotEmpty ||
            cell.topLeftCarry.isNotEmpty ||
            cell.topRightCarry.isNotEmpty) {
          return false;
        }
      }
    }
    return true;
  }

  String get previewSummary {
    final List<String> lines = [];
    for (final row in cells) {
      if (row.any((c) => c.isLine)) continue;
      final buf = StringBuffer();
      for (final cell in row) {
        final v = cell.valueForVerification.trim();
        if (v.isNotEmpty) buf.write(v);
      }
      final line = buf.toString();
      if (line.isNotEmpty) lines.add(line);
    }
    if (lines.isEmpty) return 'Calcul vide';
    if (lines.length <= 2) return lines.join(' ');
    return '${lines.take(lines.length - 1).join(' ')} = ${lines.last}';
  }

  Map<String, dynamic> toJson() => {
        'sideCarry': sideCarry,
        'cells': cells
            .map((row) => row.map((cell) => cell.toJson()).toList())
            .toList(),
      };

  void loadFromJson(Map<String, dynamic> json) {
    final rawCells = json['cells'];
    if (rawCells is List && rawCells.isNotEmpty) {
      final List<List<CellData>> loaded = [];
      for (final rawRow in rawCells) {
        if (rawRow is List && rawRow.isNotEmpty) {
          loaded.add(
            rawRow
                .map((item) => item is Map
                    ? CellData.fromJson(Map<String, dynamic>.from(item))
                    : CellData())
                .toList(),
          );
        }
      }
      if (loaded.isNotEmpty) {
        cells = loaded;
        sideCarry = (json['sideCarry'] as String?) ?? '';
        notifyListeners();
        return;
      }
    }
    reset();
  }

  void reset() {
    cells = [[CellData()]];
    sideCarry = '';
    notifyListeners();
  }
}
