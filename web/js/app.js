// app.js — Contrôleur UI Calculosore (Atelier Papier)
(function (global) {
  'use strict';

  const {
    DIGITS,
    SYMBOLS,
    GridState,
    isLineCell,
    isCrossedOut,
    crossedDigit,
    newDigit,
    nextMainValue,
    nextCarryValue,
    verifyGrid
  } = global.CalculosoreGrid;

  const auth = global.CalculosoreAuth;
  const grid = new GridState();
  let zoom = 1;

  const $ = (id) => document.getElementById(id);

  function escapeHtml(str) {
    return String(str || '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  // ==================== Rendu de la grille ====================

  function attachLongPress(el, onTap, onLongPress) {
    let timer = null;
    let longFired = false;

    el.addEventListener('pointerdown', (e) => {
      if (e.button === 2) return;
      longFired = false;
      timer = setTimeout(() => {
        longFired = true;
        onLongPress();
      }, 420);
    });

    const cancel = () => {
      if (timer) {
        clearTimeout(timer);
        timer = null;
      }
    };

    el.addEventListener('pointerup', (e) => {
      if (e.button === 2) return;
      cancel();
      if (!longFired) onTap();
    });
    el.addEventListener('pointerleave', cancel);
    el.addEventListener('pointercancel', cancel);

    el.addEventListener('contextmenu', (e) => {
      e.preventDefault();
      cancel();
      onLongPress();
    });
  }

  function renderCarryContent(el, text) {
    el.innerHTML = '';
    if (!text) return;
    if (isCrossedOut(text)) {
      const s1 = document.createElement('span');
      s1.className = 'carry-crossed';
      s1.textContent = crossedDigit(text);
      el.appendChild(s1);
      const rep = newDigit(text);
      if (rep) {
        const s2 = document.createElement('span');
        s2.textContent = rep;
        el.appendChild(s2);
      }
    } else {
      el.textContent = text;
    }
  }

  function renderMainContent(el, cell) {
    el.innerHTML = '';
    const text = cell.t || '';
    if (!text) return;
    if (isCrossedOut(text)) {
      const cd = crossedDigit(text);
      const rep = newDigit(text);
      const s1 = document.createElement('span');
      s1.className = rep ? 'digit-crossed' : 'digit-crossed solo';
      s1.textContent = cd;
      el.appendChild(s1);
      if (rep) {
        const s2 = document.createElement('span');
        s2.className = 'digit-replacement';
        s2.textContent = rep;
        el.appendChild(s2);
      }
    } else {
      el.textContent = text;
    }
  }

  function renderGrid() {
    const container = $('gridSheet');
    container.innerHTML = '';
    container.style.transform = `scale(${zoom})`;

    for (let r = 0; r < grid.rows; r++) {
      const rowEl = document.createElement('div');
      rowEl.className = 'grid-row';
      const isLineRow = grid.cells[r].some((c) => isLineCell(c));

      let minCol = grid.cols;
      let maxCol = -1;
      if (isLineRow) {
        for (let rr = 0; rr < grid.rows; rr++) {
          if (rr === r || grid.cells[rr].some((c) => isLineCell(c))) continue;
          for (let cc = 0; cc < grid.cols; cc++) {
            if ((grid.cells[rr][cc].t || '').trim()) {
              if (cc < minCol) minCol = cc;
              if (cc > maxCol) maxCol = cc;
            }
          }
        }
      }

      for (let c = 0; c < grid.cols; c++) {
        const cell = grid.cells[r][c];
        if (isLineRow) {
          const hasBounds = maxCol >= minCol;
          const showAutoLine = hasBounds ? c >= minCol && c <= maxCol : isLineCell(cell);
          const lineCell = document.createElement('div');
          lineCell.className = 'line-cell';
          lineCell.title = "Cliquer pour supprimer la barre d'opération";
          if (showAutoLine) {
            const seg = document.createElement('div');
            seg.className = 'line-segment';
            lineCell.appendChild(seg);
          }
          lineCell.addEventListener('click', () => openLineDeleteModal(r));
          lineCell.addEventListener('contextmenu', (e) => {
            e.preventDefault();
            openLineDeleteModal(r);
          });
          rowEl.appendChild(lineCell);
          continue;
        }

        const cellEl = document.createElement('div');
        cellEl.className = 'math-cell';

        // Zone retenues (haut gauche / haut droit)
        const carryRow = document.createElement('div');
        carryRow.className = 'carry-row';

        const leftCarry = document.createElement('div');
        leftCarry.className = 'carry-box';
        leftCarry.title = 'Retenue gauche (clic : défiler, appui long / clic droit : choisir)';
        renderCarryContent(leftCarry, cell.l);
        attachLongPress(
          leftCarry,
          () => grid.updateCarry(r, c, true, nextCarryValue(cell.l)),
          () => openCarryPicker(r, c, true)
        );

        const rightCarry = document.createElement('div');
        rightCarry.className = 'carry-box';
        rightCarry.title = 'Retenue droite (clic : défiler, appui long / clic droit : choisir)';
        renderCarryContent(rightCarry, cell.r);
        attachLongPress(
          rightCarry,
          () => grid.updateCarry(r, c, false, nextCarryValue(cell.r)),
          () => openCarryPicker(r, c, false)
        );

        carryRow.appendChild(leftCarry);
        carryRow.appendChild(rightCarry);

        // Zone chiffre principal
        const mainBox = document.createElement('div');
        const rank = grid.getPlaceValueRank(r, c);
        mainBox.className = `main-box ${rank !== null ? `rank-${rank}` : 'rank-default'}`;
        renderMainContent(mainBox, cell);
        attachLongPress(
          mainBox,
          () => grid.updateCell(r, c, nextMainValue(cell.t)),
          () => openMainPicker(r, c)
        );

        cellEl.appendChild(carryRow);
        cellEl.appendChild(mainBox);
        rowEl.appendChild(cellEl);
      }

      container.appendChild(rowEl);
    }

    renderPouch();
  }

  // ==================== Bourse à retenue ====================

  function renderPouch() {
    const pouch = $('carryPouch');
    const slot = $('pouchSlot');
    const hint = $('pouchHint');
    const hasVal = Boolean(grid.sideCarry);
    pouch.classList.toggle('has-value', hasVal);
    if (hasVal) {
      slot.textContent = grid.sideCarry;
      hint.textContent = '2× clic : effacer';
    } else {
      slot.innerHTML =
        '<svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><line x1="12" y1="5" x2="12" y2="19"/><line x1="5" y1="12" x2="19" y2="12"/></svg>';
      hint.textContent = 'Appui long : choisir';
    }
  }

  function initPouchEvents() {
    const slot = $('pouchSlot');
    let lastTap = 0;
    let timer = null;
    let longFired = false;

    slot.addEventListener('pointerdown', (e) => {
      if (e.button === 2) return;
      longFired = false;
      timer = setTimeout(() => {
        longFired = true;
        openPouchPicker();
      }, 420);
    });

    const cancel = () => {
      if (timer) {
        clearTimeout(timer);
        timer = null;
      }
    };

    slot.addEventListener('pointerup', (e) => {
      if (e.button === 2) return;
      cancel();
      if (longFired) return;
      const now = Date.now();
      if (grid.sideCarry && now - lastTap < 300) {
        grid.updateSideCarry('');
        lastTap = 0;
      } else {
        grid.updateSideCarry(nextCarryValue(grid.sideCarry));
        lastTap = now;
      }
    });

    slot.addEventListener('pointerleave', cancel);
    slot.addEventListener('contextmenu', (e) => {
      e.preventDefault();
      cancel();
      openPouchPicker();
    });
  }

  // ==================== Modales génériques ====================

  function openModal(html, wide = false) {
    const card = $('modalCard');
    card.className = wide ? 'modal-card wide' : 'modal-card';
    card.innerHTML = html;
    $('modalBackdrop').hidden = false;
  }

  function closeModal() {
    $('modalBackdrop').hidden = true;
    $('modalCard').innerHTML = '';
  }

  // ==================== Sélecteurs ====================

  function openMainPicker(row, col) {
    let current = grid.cells[row][col].t || '';

    function render() {
      const crossed = isCrossedOut(current);
      const cd = crossedDigit(current);
      const rep = newDigit(current);
      const isSingleDigit = !crossed && DIGITS.includes(current);
      const selected = crossed ? rep : current;

      const digitsHtml = DIGITS.map(
        (d) =>
          `<button type="button" class="picker-chip ${selected === d ? 'selected' : ''}" data-digit="${d}">${d}</button>`
      ).join('');

      const symbolsHtml = crossed
        ? ''
        : `<div class="picker-grid">
            ${SYMBOLS.map(
              (s) =>
                `<button type="button" class="picker-chip sym ${current === s ? 'selected' : ''}" data-sym="${s}">${s}</button>`
            ).join('')}
            <button type="button" class="picker-chip sym ${isLineCell(grid.cells[row][col]) ? 'selected' : ''}" data-sym="_">___</button>
          </div>`;

      const actionsHtml = current
        ? `<div class="picker-actions">
            ${isSingleDigit ? `<button type="button" class="btn btn-danger-outline" id="btnCross">Barrer ${escapeHtml(current)}</button>` : ''}
            ${crossed ? `<button type="button" class="btn btn-soft" id="btnUncross">Débarrer</button>` : ''}
            <button type="button" class="btn" id="btnClearCell">Effacer</button>
          </div>`
        : '';

      openModal(`
        <div class="modal-head">
          <h2 class="modal-title">${crossed ? `Chiffre ${escapeHtml(cd)} barré : nouveau ?` : 'Choisir un chiffre'}</h2>
          <button type="button" class="modal-close" id="btnCloseModal" aria-label="Fermer">&times;</button>
        </div>
        <div class="picker-grid">${digitsHtml}</div>
        ${symbolsHtml}
        ${actionsHtml}
      `);

      $('btnCloseModal').onclick = closeModal;
      document.querySelectorAll('[data-digit]').forEach((btn) => {
        btn.onclick = () => {
          const d = btn.dataset.digit;
          grid.updateCell(row, col, crossed ? `/${cd}${d}` : d);
          closeModal();
        };
      });
      document.querySelectorAll('[data-sym]').forEach((btn) => {
        btn.onclick = () => {
          grid.updateCell(row, col, btn.dataset.sym);
          closeModal();
        };
      });
      if ($('btnCross')) {
        $('btnCross').onclick = () => {
          current = `/${current}`;
          grid.updateCell(row, col, current);
          render();
        };
      }
      if ($('btnUncross')) {
        $('btnUncross').onclick = () => {
          grid.updateCell(row, col, cd);
          closeModal();
        };
      }
      if ($('btnClearCell')) {
        $('btnClearCell').onclick = () => {
          grid.updateCell(row, col, '');
          closeModal();
        };
      }
    }

    render();
  }

  function openCarryPicker(row, col, isLeft) {
    let current = isLeft ? grid.cells[row][col].l : grid.cells[row][col].r;

    function render() {
      const crossed = isCrossedOut(current);
      const cd = crossedDigit(current);
      const rep = newDigit(current);
      const isSingleDigit = !crossed && DIGITS.includes(current);
      const selected = crossed ? rep : current;

      const digitsHtml = DIGITS.map(
        (d) =>
          `<button type="button" class="picker-chip ${selected === d ? 'selected' : ''}" data-digit="${d}">${d}</button>`
      ).join('');

      const actionsHtml = current
        ? `<div class="picker-actions">
            ${isSingleDigit ? `<button type="button" class="btn btn-danger-outline" id="btnCross">Barrer ${escapeHtml(current)}</button>` : ''}
            ${crossed ? `<button type="button" class="btn btn-soft" id="btnUncross">Débarrer</button>` : ''}
            <button type="button" class="btn" id="btnClearCarry">Effacer</button>
          </div>`
        : '';

      openModal(`
        <div class="modal-head">
          <h2 class="modal-title">${crossed ? `Retenue ${escapeHtml(cd)} barrée : nouvelle ?` : isLeft ? 'Retenue gauche' : 'Retenue droite'}</h2>
          <button type="button" class="modal-close" id="btnCloseModal" aria-label="Fermer">&times;</button>
        </div>
        <div class="picker-grid">${digitsHtml}</div>
        ${actionsHtml}
      `);

      $('btnCloseModal').onclick = closeModal;
      document.querySelectorAll('[data-digit]').forEach((btn) => {
        btn.onclick = () => {
          const d = btn.dataset.digit;
          grid.updateCarry(row, col, isLeft, crossed ? `/${cd}${d}` : d);
          closeModal();
        };
      });
      if ($('btnCross')) {
        $('btnCross').onclick = () => {
          current = `/${current}`;
          grid.updateCarry(row, col, isLeft, current);
          render();
        };
      }
      if ($('btnUncross')) {
        $('btnUncross').onclick = () => {
          grid.updateCarry(row, col, isLeft, cd);
          closeModal();
        };
      }
      if ($('btnClearCarry')) {
        $('btnClearCarry').onclick = () => {
          grid.updateCarry(row, col, isLeft, '');
          closeModal();
        };
      }
    }

    render();
  }

  function openPouchPicker() {
    const current = grid.sideCarry;
    const digitsHtml = DIGITS.map(
      (d) => `<button type="button" class="picker-chip ${current === d ? 'selected' : ''}" data-pouch="${d}">${d}</button>`
    ).join('');

    openModal(`
      <div class="modal-head">
        <h2 class="modal-title">Bourse à retenue</h2>
        <button type="button" class="modal-close" id="btnCloseModal" aria-label="Fermer">&times;</button>
      </div>
      <div class="picker-grid">${digitsHtml}</div>
      ${current ? `<div class="picker-actions"><button type="button" class="btn btn-danger-outline" id="btnClearPouch">Supprimer la retenue</button></div>` : ''}
    `);

    $('btnCloseModal').onclick = closeModal;
    document.querySelectorAll('[data-pouch]').forEach((btn) => {
      btn.onclick = () => {
        grid.updateSideCarry(btn.dataset.pouch);
        closeModal();
      };
    });
    if ($('btnClearPouch')) {
      $('btnClearPouch').onclick = () => {
        grid.updateSideCarry('');
        closeModal();
      };
    }
  }

  function openLineDeleteModal(row) {
    openModal(`
      <div class="modal-head">
        <h2 class="modal-title">Barre d'opération</h2>
        <button type="button" class="modal-close" id="btnCloseModal" aria-label="Fermer">&times;</button>
      </div>
      <p class="verify-msg">Voulez-vous supprimer cette barre d'opération ?</p>
      <div class="picker-actions">
        <button type="button" class="btn" id="btnCancelLine">Annuler</button>
        <button type="button" class="btn btn-danger-outline" id="btnDeleteLine">Supprimer</button>
      </div>
    `);
    $('btnCloseModal').onclick = closeModal;
    $('btnCancelLine').onclick = closeModal;
    $('btnDeleteLine').onclick = () => {
      grid.clearLineRow(row);
      closeModal();
    };
  }

  // ==================== Vérification (Pro) ====================

  function handleVerify() {
    if (!auth.getState().isPro) {
      openAccountModal('Vérification automatique des calculs');
      return;
    }
    const res = verifyGrid(grid);
    if (res.ok) {
      openModal(`
        <div class="verify-hero">
          <img src="icons/Icon-192.png" alt="Calculosore" />
          <h2 class="modal-title" style="color:var(--fd-success); font-size:1.4rem; margin-bottom:8px;">Bravo !</h2>
          <p class="verify-msg">Le calcul est parfaitement exact. Tu es un champion des chiffres !</p>
          <button type="button" class="btn btn-success" id="btnOkVerify" style="padding:10px 28px;">Super !</button>
        </div>
      `);
      $('btnOkVerify').onclick = closeModal;
    } else {
      openModal(`
        <div class="modal-head">
          <h2 class="modal-title" style="color:var(--fd-danger);">À vérifier</h2>
          <button type="button" class="modal-close" id="btnCloseModal" aria-label="Fermer">&times;</button>
        </div>
        <p class="verify-msg">${escapeHtml(res.message)}</p>
        <div class="picker-actions">
          <button type="button" class="btn btn-primary" id="btnFix">Corriger</button>
        </div>
      `);
      $('btnCloseModal').onclick = closeModal;
      $('btnFix').onclick = closeModal;
    }
  }

  // ==================== Calculs enregistrés (Pro) ====================

  async function openSavedModal() {
    if (!auth.getState().isPro) {
      openAccountModal('Enregistrement des calculs');
      return;
    }

    async function renderList() {
      const items = await auth.listSavedCalculations();
      const listHtml =
        items.length === 0
          ? `<div class="modal-note" style="text-align:center;">Aucun calcul enregistré pour le moment.</div>`
          : items
              .map(
                (it) => `
                <div class="saved-item">
                  <div>
                    <div class="saved-item-title">${escapeHtml(it.title)}</div>
                    <div class="saved-item-preview">${escapeHtml(it.preview || '')}</div>
                  </div>
                  <div style="display:flex; gap:6px;">
                    <button type="button" class="btn btn-soft" data-load="${escapeHtml(it.id)}">Ouvrir</button>
                    <button type="button" class="btn btn-danger-outline" data-del="${escapeHtml(it.id)}">Suppr.</button>
                  </div>
                </div>`
              )
              .join('');

      openModal(
        `
        <div class="modal-head">
          <h2 class="modal-title">Mes calculs enregistrés</h2>
          <button type="button" class="modal-close" id="btnCloseModal" aria-label="Fermer">&times;</button>
        </div>
        <div class="input-row">
          <input type="text" class="text-input" id="calcTitleInput" placeholder="Nom du calcul (ex. Exercice CE2)" value="${escapeHtml(grid.isEmpty ? '' : grid.previewSummary)}" />
          <button type="button" class="btn btn-primary" id="btnSaveCalc">Enregistrer</button>
        </div>
        <div class="status-msg" id="savedStatus"></div>
        <div class="saved-list">${listHtml}</div>
      `,
        true
      );

      $('btnCloseModal').onclick = closeModal;
      $('btnSaveCalc').onclick = async () => {
        if (grid.isEmpty) {
          $('savedStatus').className = 'status-msg error';
          $('savedStatus').textContent = 'La grille est vide.';
          return;
        }
        const res = await auth.saveCalculation({
          title: $('calcTitleInput').value,
          preview: grid.previewSummary,
          gridData: grid.toJson()
        });
        if (!res.ok) {
          $('savedStatus').className = 'status-msg error';
          $('savedStatus').textContent = res.error;
        } else {
          await renderList();
        }
      };

      document.querySelectorAll('[data-load]').forEach((btn) => {
        btn.onclick = () => {
          const found = items.find((x) => String(x.id) === btn.dataset.load);
          if (found && found.grid_data) {
            grid.loadFromJson(found.grid_data);
            closeModal();
          }
        };
      });

      document.querySelectorAll('[data-del]').forEach((btn) => {
        btn.onclick = async () => {
          await auth.deleteCalculation(btn.dataset.del);
          await renderList();
        };
      });
    }

    await renderList();
  }

  // ==================== Compte & Pass Éducatif Pro ====================

  function openAccountModal(lockedFeature = '') {
    const st = auth.getState();
    const cfg = global.CalculosoreConfig || {};

    const lockedHtml = lockedFeature
      ? `<div class="modal-note locked">Fonctionnalité réservée au Pass Éducatif Pro : ${escapeHtml(lockedFeature)}</div>`
      : '';

    const userHtml = st.isSignedIn
      ? `<div class="modal-note">
          Connecté en tant que <strong>${escapeHtml(st.user.name)}</strong> (${escapeHtml(st.user.email)})<br/>
          Statut : <strong>${st.isPro ? 'Pass Éducatif Pro actif' : 'Version gratuite'}</strong>
          ${st.subscription.fromOfflineCache ? ' <em>(cache hors-ligne)</em>' : ''}
        </div>`
      : `<div style="display:flex; flex-direction:column; gap:8px; margin-bottom:14px;">
          <button type="button" class="btn btn-primary" id="btnGoogleSignIn">Continuer avec Google</button>
          <div class="input-row">
            <input type="email" class="text-input" id="magicEmailInput" placeholder="votre@email.fr" />
            <button type="button" class="btn btn-soft" id="btnMagicLink">Lien e-mail</button>
          </div>
        </div>`;

    const subHtml = st.isPro
      ? `<div class="picker-actions">
          <button type="button" class="btn btn-soft" id="btnPortal">Gérer mon abonnement</button>
          <button type="button" class="btn" id="btnSignOut">Déconnexion</button>
        </div>`
      : `<div class="plan-grid">
          <div class="plan-card">
            <strong>Mensuel</strong>
            <div class="plan-price">${escapeHtml(cfg.PRICING?.monthlyLabel || '2,95 € / mois')}</div>
            <span style="font-size:0.8rem; color:var(--fd-muted);">Sans engagement</span>
            <button type="button" class="btn btn-soft" id="btnBuyMonthly">Choisir</button>
          </div>
          <div class="plan-card featured">
            <strong>Annuel · ${escapeHtml(cfg.PRICING?.yearlySavings || '-15 %')}</strong>
            <div class="plan-price">${escapeHtml(cfg.PRICING?.yearlyLabel || '29,95 € / an')}</div>
            <span style="font-size:0.8rem; color:var(--fd-muted);">Valable sur toutes les applis Faunedamental</span>
            <button type="button" class="btn btn-primary" id="btnBuyYearly">Choisir</button>
          </div>
        </div>
        ${st.isSignedIn ? `<div class="picker-actions"><button type="button" class="btn" id="btnSignOut">Déconnexion</button></div>` : ''}`;

    const demoHtml = st.isDemoMode
      ? `<div style="margin-top:12px; text-align:center;">
          <button type="button" class="btn btn-soft" id="btnDemoToggle">Mode aperçu : Simuler Gratuit / Pro</button>
        </div>`
      : '';

    openModal(
      `
      <div class="modal-head">
        <h2 class="modal-title">Pass Éducatif Pro · Faunedamental</h2>
        <button type="button" class="modal-close" id="btnCloseModal" aria-label="Fermer">&times;</button>
      </div>
      ${lockedHtml}
      ${userHtml}
      <p style="font-size:0.86rem; color:var(--fd-muted); margin:0 0 8px;">
        Un seul abonnement débloque <strong>Calculosore</strong> (vérification stricte + calculs enregistrés), <strong>CaméléMots</strong> et <strong>Léoparle</strong>.
      </p>
      ${subHtml}
      ${demoHtml}
      <div class="status-msg" id="authStatus"></div>
    `,
      true
    );

    $('btnCloseModal').onclick = closeModal;

    const showStatus = (res) => {
      const el = $('authStatus');
      if (!el) return;
      el.className = res.ok ? 'status-msg' : 'status-msg error';
      el.textContent = res.ok ? res.message || '' : res.error || 'Une erreur est survenue.';
    };

    if ($('btnGoogleSignIn')) {
      $('btnGoogleSignIn').onclick = async () => showStatus(await auth.signInWithGoogle());
    }
    if ($('btnMagicLink')) {
      $('btnMagicLink').onclick = async () => showStatus(await auth.signInWithMagicLink($('magicEmailInput').value));
    }
    if ($('btnBuyMonthly')) {
      $('btnBuyMonthly').onclick = async () => showStatus(await auth.startCheckout('monthly'));
    }
    if ($('btnBuyYearly')) {
      $('btnBuyYearly').onclick = async () => showStatus(await auth.startCheckout('yearly'));
    }
    if ($('btnPortal')) {
      $('btnPortal').onclick = async () => showStatus(await auth.openBillingPortal());
    }
    if ($('btnSignOut')) {
      $('btnSignOut').onclick = async () => {
        await auth.signOut();
        closeModal();
      };
    }
    if ($('btnDemoToggle')) {
      $('btnDemoToggle').onclick = () => {
        auth.toggleDemoPro();
        openAccountModal(lockedFeature);
      };
    }
  }

  function updateAccountHeader() {
    const st = auth.getState();
    const btn = $('accountBtn');
    const avatar = $('accountAvatar');
    const label = $('accountLabel');
    const pill = $('accountProPill');

    btn.classList.toggle('is-pro', st.isPro);
    pill.hidden = !st.isPro;

    if (st.isSignedIn && st.user) {
      if (st.user.avatarUrl) {
        avatar.innerHTML = `<img src="${escapeHtml(st.user.avatarUrl)}" alt="" />`;
      } else {
        avatar.textContent = st.user.initials;
      }
      label.textContent = st.isPro ? st.user.name.split(' ')[0] : 'Passer Pro';
    } else {
      avatar.innerHTML =
        '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><path d="M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2"/><circle cx="12" cy="7" r="4"/></svg>';
      label.textContent = 'Connexion';
    }

    document.querySelectorAll('.pro-lock-badge').forEach((el) => {
      el.hidden = st.isPro;
    });
  }

  // ==================== Initialisation ====================

  function showToast(msg) {
    $('toastText').textContent = msg;
    $('toastBanner').hidden = false;
  }

  async function boot() {
    grid.subscribe(renderGrid);
    auth.subscribe(updateAccountHeader);

    $('btnSaved').onclick = openSavedModal;
    $('btnVerify').onclick = handleVerify;
    $('btnReset').onclick = () => grid.reset();
    $('accountBtn').onclick = () => openAccountModal();
    $('toastClose').onclick = () => ($('toastBanner').hidden = true);
    $('modalBackdrop').addEventListener('click', (e) => {
      if (e.target === $('modalBackdrop')) closeModal();
    });
    document.addEventListener('keydown', (e) => {
      if (e.key === 'Escape' && !$('modalBackdrop').hidden) closeModal();
    });

    $('zoomOut').onclick = () => {
      zoom = Math.max(0.6, +(zoom - 0.1).toFixed(2));
      $('gridSheet').style.transform = `scale(${zoom})`;
    };
    $('zoomIn').onclick = () => {
      zoom = Math.min(1.5, +(zoom + 0.1).toFixed(2));
      $('gridSheet').style.transform = `scale(${zoom})`;
    };

    initPouchEvents();
    renderGrid();
    await auth.init();
    updateAccountHeader();

    const params = new URLSearchParams(global.location.search);
    if (params.get('checkout') === 'success') {
      await auth.refreshSubscription();
      showToast('Merci ! Votre Pass Éducatif Pro est maintenant actif sur toute la suite Faunedamental.');
    }

    if ('serviceWorker' in navigator && (global.location.protocol === 'https:' || global.location.hostname === 'localhost')) {
      navigator.serviceWorker.register('./sw.js').catch(() => {});
    }
  }

  document.addEventListener('DOMContentLoaded', boot);
})(window);
