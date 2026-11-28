// grid.js — Moteur complet de la grille Calculosore + vérificateur strict
// Portage fidèle de cell_data.dart, grid_state.dart et verifier_service.dart
(function (global) {
  'use strict';

  const DIGITS = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
  const CARRY_DIGITS = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'];
  const SYMBOLS = ['+', '-', 'x', ','];

  function createCell(text = '', topLeftCarry = '', topRightCarry = '') {
    return { t: text, l: topLeftCarry, r: topRightCarry };
  }

  function isLineCell(cell) {
    const t = cell.t || '';
    return t.length > 0 && /^_+$/.test(t);
  }

  function isCrossedOut(text) {
    return typeof text === 'string' && text.startsWith('/') && text.length >= 2;
  }

  function crossedDigit(text) {
    return isCrossedOut(text) ? text[1] : '';
  }

  function newDigit(text) {
    return isCrossedOut(text) && text.length >= 3 ? text.slice(2) : '';
  }

  function valueForVerification(cell) {
    const t = cell.t || '';
    return isCrossedOut(t) ? crossedDigit(t) : t;
  }

  function isDigitChar(str) {
    return typeof str === 'string' && str.length === 1 && str >= '0' && str <= '9';
  }

  function isDigitCell(cell) {
    return isDigitChar(valueForVerification(cell).trim());
  }

  function isNumberPart(cell) {
    const v = valueForVerification(cell).trim();
    return isDigitChar(v) || v === ',';
  }

  function nextMainValue(text) {
    if (isCrossedOut(text)) {
      const cd = crossedDigit(text);
      const cur = newDigit(text);
      if (!cur) return `/${cd}0`;
      const idx = DIGITS.indexOf(cur);
      if (idx === -1) return `/${cd}0`;
      if (idx === DIGITS.length - 1) return `/${cd}`;
      return `/${cd}${DIGITS[idx + 1]}`;
    }
    const symIdx = SYMBOLS.indexOf(text);
    if (symIdx !== -1) {
      return symIdx === SYMBOLS.length - 1 ? '' : SYMBOLS[symIdx + 1];
    }
    if (!text) return '0';
    const idx = DIGITS.indexOf(text);
    if (idx === -1) return '0';
    if (idx === DIGITS.length - 1) return '';
    return DIGITS[idx + 1];
  }

  function nextCarryValue(text) {
    if (isCrossedOut(text)) {
      const cd = crossedDigit(text);
      const cur = newDigit(text);
      if (!cur) return `/${cd}1`;
      const idx = CARRY_DIGITS.indexOf(cur);
      if (idx === -1) return `/${cd}1`;
      if (idx === CARRY_DIGITS.length - 1) return `/${cd}`;
      return `/${cd}${CARRY_DIGITS[idx + 1]}`;
    }
    if (!text) return '1';
    const idx = CARRY_DIGITS.indexOf(text);
    if (idx === -1) return '1';
    if (idx === CARRY_DIGITS.length - 1) return '';
    return CARRY_DIGITS[idx + 1];
  }

  class GridState {
    constructor() {
      this.cells = [[createCell()]];
      this.sideCarry = '';
      this._listeners = new Set();
    }

    get rows() {
      return this.cells.length;
    }

    get cols() {
      return this.cells.length > 0 ? this.cells[0].length : 0;
    }

    subscribe(fn) {
      this._listeners.add(fn);
      return () => this._listeners.delete(fn);
    }

    notify() {
      this._listeners.forEach((fn) => fn());
    }

    updateCell(row, col, value) {
      this.cells[row][col].t = value;
      if (value) {
        if (row === 0) {
          this.cells.unshift(Array.from({ length: this.cols }, () => createCell()));
          row++;
        }
        if (row === this.rows - 1) {
          this.cells.push(Array.from({ length: this.cols }, () => createCell()));
        }
        if (col === 0) {
          this.cells.forEach((r) => r.unshift(createCell()));
          col++;
        }
        if (col === this.cols - 1) {
          this.cells.forEach((r) => r.push(createCell()));
        }
      } else {
        this._shrinkEmptyEdges();
      }
      this.notify();
    }

    clearLineRow(row) {
      if (row < 0 || row >= this.rows) return;
      this.cells[row].forEach((c) => {
        if (isLineCell(c)) c.t = '';
      });
      this._shrinkEmptyEdges();
      this.notify();
    }

    updateCarry(row, col, isLeft, value) {
      if (isLeft) this.cells[row][col].l = value;
      else this.cells[row][col].r = value;
      this.notify();
    }

    updateSideCarry(value) {
      this.sideCarry = value;
      this.notify();
    }

    _isRowEmpty(r) {
      return this.cells[r].every((c) => !c.t && !c.l && !c.r);
    }

    _isColEmpty(c) {
      return this.cells.every((row) => !row[c].t && !row[c].l && !row[c].r);
    }

    _shrinkEmptyEdges() {
      while (this.rows > 1 && this._isRowEmpty(0) && this._isRowEmpty(1)) {
        this.cells.shift();
      }
      while (this.rows > 1 && this._isRowEmpty(this.rows - 1) && this._isRowEmpty(this.rows - 2)) {
        this.cells.pop();
      }
      while (this.cols > 1 && this._isColEmpty(0) && this._isColEmpty(1)) {
        this.cells.forEach((r) => r.shift());
      }
      while (this.cols > 1 && this._isColEmpty(this.cols - 1) && this._isColEmpty(this.cols - 2)) {
        this.cells.forEach((r) => r.pop());
      }
    }

    // 0 = unités (bleu), 1 = dizaines (rouge), 2 = centaines (vert), 3 = milliers (jaune/ocre), null = autres
    getPlaceValueRank(row, col) {
      if (row < 0 || row >= this.rows || col < 0 || col >= this.cols) return null;
      const cell = this.cells[row][col];
      if (!isDigitCell(cell)) return null;

      let startCol = col;
      while (startCol > 0 && isNumberPart(this.cells[row][startCol - 1])) startCol--;
      let endCol = col;
      while (endCol < this.cols - 1 && isNumberPart(this.cells[row][endCol + 1])) endCol++;

      let commaCol = -1;
      for (let c = startCol; c <= endCol; c++) {
        if (valueForVerification(this.cells[row][c]).trim() === ',') {
          commaCol = c;
          break;
        }
      }

      const unitCol = commaCol !== -1 ? commaCol - 1 : endCol;
      const rank = unitCol - col;
      if (rank < 0 || rank > 3) return null;
      return rank;
    }

    get isEmpty() {
      if (this.sideCarry) return false;
      return this.cells.every((row) => row.every((c) => !c.t && !c.l && !c.r));
    }

    get previewSummary() {
      const lines = [];
      for (const row of this.cells) {
        if (row.some((c) => isLineCell(c))) continue;
        let line = '';
        for (const cell of row) {
          const v = valueForVerification(cell).trim();
          if (v) line += v;
        }
        if (line) lines.push(line);
      }
      if (lines.length === 0) return 'Calcul vide';
      if (lines.length <= 2) return lines.join(' ');
      return `${lines.slice(0, -1).join(' ')} = ${lines[lines.length - 1]}`;
    }

    toJson() {
      return {
        sideCarry: this.sideCarry,
        cells: this.cells.map((row) => row.map((c) => ({ t: c.t || '', l: c.l || '', r: c.r || '' })))
      };
    }

    loadFromJson(json) {
      if (json && Array.isArray(json.cells) && json.cells.length > 0) {
        const loaded = json.cells
          .filter((r) => Array.isArray(r) && r.length > 0)
          .map((row) => row.map((item) => createCell(item?.t || '', item?.l || '', item?.r || '')));
        if (loaded.length > 0) {
          this.cells = loaded;
          this.sideCarry = typeof json.sideCarry === 'string' ? json.sideCarry : '';
          this.notify();
          return;
        }
      }
      this.reset();
    }

    reset() {
      this.cells = [[createCell()]];
      this.sideCarry = '';
      this.notify();
    }
  }

  // ==================== Vérificateur strict ====================

  function rowHasDigits(state, row) {
    for (let c = 0; c < state.cols; c++) {
      const t = valueForVerification(state.cells[row][c]).trim();
      if (t && t !== '+' && t !== '-' && t !== 'x' && t !== '*' && t !== '=') return true;
    }
    return false;
  }

  function colHasData(state, col) {
    return state.cells.some((row) => (row[col].t || '').trim().length > 0);
  }

  function parseCell(cell) {
    const t = valueForVerification(cell).trim();
    if (!t || t === ',') return 0;
    const digits = t.replace(/[^0-9]/g, '');
    return digits ? parseInt(digits, 10) : 0;
  }

  function parseCellOrMinus1(cell) {
    const t = valueForVerification(cell).trim();
    if (!t) return -1;
    if (t === ',') return -2;
    const digits = t.replace(/[^0-9]/g, '');
    return digits ? parseInt(digits, 10) : -1;
  }

  function countDecimals(state, row) {
    let commaIdx = -1;
    let lastDigitIdx = -1;
    for (let c = 0; c < state.cols; c++) {
      const t = valueForVerification(state.cells[row][c]).trim();
      if (t === ',') commaIdx = c;
      if (t && /[0-9]/.test(t)) lastDigitIdx = c;
    }
    return commaIdx === -1 ? 0 : lastDigitIdx - commaIdx;
  }

  function readRowAsNumber(state, row, excludeOperator = false) {
    let sb = '';
    for (let c = 0; c < state.cols; c++) {
      const t = valueForVerification(state.cells[row][c]).trim();
      if (excludeOperator && (t === 'x' || t === '*' || t === '+' || t === '-')) continue;
      if (t && /[0-9]/.test(t)) sb += t;
    }
    return sb ? parseInt(sb, 10) : 0;
  }

  function readRowAsDouble(state, row) {
    let s = '';
    for (let c = 0; c < state.cols; c++) {
      const t = valueForVerification(state.cells[row][c]).trim();
      if (t === ',') s += '.';
      else if (t && /[0-9]/.test(t)) s += t;
    }
    const val = parseFloat(s);
    return Number.isNaN(val) ? 0 : val;
  }

  function checkAlignment(state, lineRow) {
    const rowsToCheck = [];
    for (let i = 0; i < state.rows; i++) {
      if (i === lineRow) continue;
      if (rowHasDigits(state, i)) rowsToCheck.push(i);
    }
    if (rowsToCheck.length === 0) return { ok: true };

    let globalCommaCol = -1;
    for (const r of rowsToCheck) {
      for (let c = 0; c < state.cols; c++) {
        if (valueForVerification(state.cells[r][c]).trim() === ',') {
          if (globalCommaCol === -1) {
            globalCommaCol = c;
          } else if (globalCommaCol !== c) {
            return {
              ok: false,
              message:
                "Les virgules ne sont pas alignées !\nEn calcul posé, toutes les virgules doivent être dans la même colonne."
            };
          }
        }
      }
    }

    let expectedRightmostIfNoComma = -1;
    let refRowIndex = -1;
    for (const r of rowsToCheck) {
      let rightmostDigitCol = -1;
      let hasCommaInRow = false;
      for (let c = 0; c < state.cols; c++) {
        const t = valueForVerification(state.cells[r][c]).trim();
        if (t === ',') {
          hasCommaInRow = true;
          rightmostDigitCol = c - 1;
          break;
        }
        if (t && /[0-9]/.test(t)) rightmostDigitCol = c;
      }

      if (rightmostDigitCol !== -1) {
        if (globalCommaCol !== -1) {
          if (rightmostDigitCol !== globalCommaCol - 1 && !hasCommaInRow) {
            return {
              ok: false,
              message: `Mauvais alignement !\nLe nombre entier à la ligne ${r + 1} doit avoir son chiffre des unités juste avant la colonne de la virgule.`
            };
          }
        } else {
          if (expectedRightmostIfNoComma === -1) {
            expectedRightmostIfNoComma = rightmostDigitCol;
            refRowIndex = r;
          } else if (rightmostDigitCol !== expectedRightmostIfNoComma) {
            return {
              ok: false,
              message: `Les nombres ne sont pas bien alignés !\nLe nombre à la ligne ${r + 1} ne finit pas dans la même colonne que celui de la ligne ${refRowIndex + 1}.\nVérifie que les unités sont bien les unes sous les autres.`
            };
          }
        }
      }
    }

    for (const r of rowsToCheck) {
      let leftmost = -1;
      let rightmost = -1;
      for (let c = 0; c < state.cols; c++) {
        const t = valueForVerification(state.cells[r][c]).trim();
        if (t && t !== '+' && t !== '-' && t !== 'x' && t !== '*' && t !== '=') {
          if (leftmost === -1) leftmost = c;
          rightmost = c;
        }
      }
      if (leftmost === -1) continue;
      for (let c = leftmost; c <= rightmost; c++) {
        const t = valueForVerification(state.cells[r][c]).trim();
        if (!t) {
          return {
            ok: false,
            message: `Les chiffres à la ligne ${r + 1} ne sont pas alignés !\nIl y a un trou entre les chiffres.`
          };
        }
      }
    }
    return { ok: true };
  }

  function verifyAddition(state, lineRow) {
    const operandRows = [];
    for (let r = 0; r < lineRow; r++) {
      if (rowHasDigits(state, r)) operandRows.push(r);
    }

    let carry = 0;
    for (let col = state.cols - 1; col >= 0; col--) {
      if (!colHasData(state, col)) continue;

      const isCommaCol = operandRows.some((r) => valueForVerification(state.cells[r][col]).trim() === ',');
      if (isCommaCol) {
        if (valueForVerification(state.cells[lineRow + 1][col]).trim() !== ',') {
          return { ok: false, message: 'Tu as oublié la virgule dans le résultat !' };
        }
        continue;
      }

      let sum = carry;
      const values = [];
      for (const r of operandRows) {
        const val = parseCell(state.cells[r][col]);
        sum += val;
        if (val !== 0 || state.cells[r][col].t) values.push(val);
      }

      const expected = sum % 10;
      const nextCarry = Math.floor(sum / 10);
      const userResult = parseCellOrMinus1(state.cells[lineRow + 1][col]);

      if (values.length === 0 && carry === 0 && userResult === -1) continue;

      if (userResult === -1 && sum > 0) {
        return { ok: false, message: 'Il manque le résultat dans une colonne.' };
      }

      if (userResult !== expected && userResult !== -1) {
        let detail = values.join(' + ');
        if (carry > 0) detail += ` + retenue ${carry}`;
        return {
          ok: false,
          message: `Erreur ! ${detail} = ${sum}.\nOn écrit ${expected} en bas et on retient ${nextCarry}.`
        };
      }
      carry = nextCarry;
    }

    if (carry > 0) {
      return {
        ok: false,
        message: `Tu as oublié la dernière retenue (${carry}) ! Il faut la descendre.`
      };
    }

    return { ok: true };
  }

  function verifySubtraction(state, lineRow) {
    const operandRows = [];
    for (let r = 0; r < lineRow; r++) {
      if (rowHasDigits(state, r)) operandRows.push(r);
    }
    if (operandRows.length === 0) return { ok: false, message: 'Aucun nombre trouvé.' };

    let borrow = 0;
    for (let col = state.cols - 1; col >= 0; col--) {
      if (!colHasData(state, col)) continue;

      const isCommaCol = operandRows.some((r) => valueForVerification(state.cells[r][col]).trim() === ',');
      if (isCommaCol) {
        if (valueForVerification(state.cells[lineRow + 1][col]).trim() !== ',') {
          return { ok: false, message: 'Tu as oublié la virgule dans le résultat !' };
        }
        continue;
      }

      let currentVal = parseCell(state.cells[operandRows[0]][col]) - borrow;
      let subtrahendSum = 0;
      for (let i = 1; i < operandRows.length; i++) {
        subtrahendSum += parseCell(state.cells[operandRows[i]][col]);
      }

      let nextBorrow = 0;
      while (currentVal < subtrahendSum) {
        currentVal += 10;
        nextBorrow++;
      }

      const expected = currentVal - subtrahendSum;
      const userResult = parseCellOrMinus1(state.cells[lineRow + 1][col]);

      if (userResult === -1 && (currentVal > 0 || subtrahendSum > 0 || borrow > 0)) {
        const allEmpty = operandRows.every((r) => !state.cells[r][col].t);
        if (!allEmpty) {
          return { ok: false, message: 'Il manque le résultat dans une colonne.' };
        }
      }

      if (userResult !== expected && userResult !== -1) {
        return { ok: false, message: 'Erreur de calcul dans une colonne de la soustraction !' };
      }
      borrow = nextBorrow;
    }

    return { ok: true };
  }

  function verifyMultiplication(state, lineRow1, lineRows) {
    const op1 = readRowAsNumber(state, lineRow1 - 2);
    const op2 = readRowAsNumber(state, lineRow1 - 1, true);

    if (op1 === 0 || op2 === 0) {
      return { ok: false, message: 'Je ne trouve pas les deux nombres à multiplier.' };
    }

    const dec1 = countDecimals(state, lineRow1 - 2);
    const dec2 = countDecimals(state, lineRow1 - 1);
    const expectedDecimals = dec1 + dec2;
    const expectedFinal = (op1 * op2) / Math.pow(10, expectedDecimals);

    const lastRow = lineRows[lineRows.length - 1] + 1;
    if (lastRow >= state.rows) {
      return { ok: false, message: 'Il manque le résultat final.' };
    }

    const userFinal = readRowAsDouble(state, lastRow);
    if (Math.abs(userFinal - expectedFinal) > 0.000001) {
      let msg = "Le résultat n'est pas correct !\n";
      msg += `Sans les virgules : ${op1} × ${op2} = ${op1 * op2}.`;
      if (expectedDecimals > 0) {
        msg += `\nAvec les virgules (${dec1} + ${dec2} = ${expectedDecimals} chiffres après la virgule), on devrait avoir ${String(expectedFinal).replace('.', ',')}.`;
      }
      return { ok: false, message: msg };
    }

    return { ok: true };
  }

  function verifyGrid(state) {
    const lineRows = [];
    for (let i = 0; i < state.rows; i++) {
      if (state.cells[i].some((c) => isLineCell(c))) lineRows.push(i);
    }

    if (lineRows.length === 0) {
      return {
        ok: false,
        message:
          "La ligne de séparation (___) est obligatoire.\nFais un appui long (ou clic droit) sur une case et choisis la barre (___) pour séparer le calcul du résultat."
      };
    }

    const lineRow = lineRows[0];
    if (lineRow < 2) {
      return {
        ok: false,
        message: 'Il faut au moins deux lignes au-dessus de la ligne de séparation.'
      };
    }
    if (lineRow >= state.rows - 1) {
      return {
        ok: false,
        message: 'Il manque le résultat en dessous de la ligne.'
      };
    }

    let op = '';
    const opRow = lineRow - 1;
    for (let j = 0; j < state.cols; j++) {
      const t = valueForVerification(state.cells[opRow][j]).trim();
      if (t === '+' || t === '-' || t === 'x' || t === '*') op = t;
    }

    if (!op) {
      return {
        ok: false,
        message:
          "Le signe de l'opération (+, -, x) doit être placé sur la ligne juste au-dessus de la barre, à gauche du nombre."
      };
    }

    const align = checkAlignment(state, lineRow);
    if (!align.ok) return align;

    if (op === '+') return verifyAddition(state, lineRow);
    if (op === '-') return verifySubtraction(state, lineRow);
    if (op === 'x' || op === '*') return verifyMultiplication(state, lineRow, lineRows);

    return { ok: false, message: 'Opération non reconnue.' };
  }

  global.CalculosoreGrid = {
    DIGITS,
    CARRY_DIGITS,
    SYMBOLS,
    GridState,
    isLineCell,
    isCrossedOut,
    crossedDigit,
    newDigit,
    nextMainValue,
    nextCarryValue,
    verifyGrid
  };
})(window);
