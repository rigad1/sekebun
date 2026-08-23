const tabs = [...document.querySelectorAll('.view-tab')];
const views = [...document.querySelectorAll('.prototype-view')];

const recoveryCases = {
  fertilizer: {
    kicker: 'Destination ambiguity', title: 'Purchased fertilizer for Rp6,840,000.',
    summary: 'The receipt proves the purchase. It does not prove where—or whether—the fertilizer was applied.',
    source: '12 sacks · Rp570,000 each', proposal: 'Input purchase + expense', boundary: 'Fertilizer application',
    decision: 'Choose Block A, Block D, farm-wide, or file only',
    actions: ['Choose destination', 'File only', 'View source'],
    results: ['Destination picker opened. No block is preselected.', 'Evidence filed without changing fertilizer completion.', 'Original receipt opened; extracted amounts remain linked.']
  },
  durian: {
    kicker: 'Observation without diagnosis', title: 'Several durian leaves appear yellow near Block B.',
    summary: 'A photo can support an observation. It cannot safely invent a disease, treatment, or agronomy prescription.',
    source: 'Photo + owner note', proposal: 'Field observation', boundary: 'Disease or treatment',
    decision: 'Confirm area and owner wording', actions: ['Save observation', 'Edit wording', 'File photo only'],
    results: ['Observation saved to Durian · Block B with its photo.', 'Owner wording opened for correction; source remains unchanged.', 'Photo filed with no diagnosis or activity.']
  },
  letter: {
    kicker: 'Knowledge without activity', title: 'Land-tax letter received for Kebun Keluarga.',
    summary: 'Some evidence matters because it must be remembered, not because farm work occurred.',
    source: 'Letter · due 30 September', proposal: 'Filed document + optional reminder', boundary: 'Payment or completed work',
    decision: 'File only or add a due-date task', actions: ['File and remind me', 'File only', 'View document'],
    results: ['Document filed and a due-date task created atomically.', 'Document filed; no activity or task created.', 'Original letter opened at the referenced page.']
  },
  duplicate: {
    kicker: 'Duplicate suspected', title: 'This WhatsApp screenshot was already added 3 days ago.',
    summary: 'A matching fingerprint blocks duplicate records by default while keeping the owner in control.',
    source: 'Exact image hash match', proposal: 'Earlier palm sale evidence', boundary: 'A second sale record',
    decision: 'Inspect earlier item or intentionally keep a copy', actions: ['View earlier item', 'Keep another copy', 'Dismiss'],
    results: ['Earlier evidence and its confirmed records opened.', 'A second evidence item was kept; no record duplicated automatically.', 'Duplicate prompt dismissed; existing item unchanged.']
  },
  offline: {
    kicker: 'Offline and durable', title: 'Saved on this iPhone. Waiting for connection.',
    summary: 'The source is visible immediately. Network failure changes processing state, never whether capture succeeded.',
    source: 'Receipt stored locally', proposal: 'Not processed yet', boundary: 'A successful extraction',
    decision: 'Leave, retry, or file manually', actions: ['Retry now', 'File manually', 'Close'],
    results: ['Retry queued; the item remains visible while connecting.', 'Manual filing opened with the original receipt attached.', 'Closed safely. Processing remains in Inbox.']
  },
  failed: {
    kicker: 'Model could not read source', title: 'Sekebun could not produce a safe proposal.',
    summary: 'Failure is explicit. A deterministic guess must never masquerade as successful AI extraction.',
    source: 'Original source preserved', proposal: 'No proposal', boundary: 'Any inferred farm fact',
    decision: 'Retry, add context, file only, or discard', actions: ['Add details manually', 'Retry reading', 'File only'],
    results: ['Manual details opened beside the unchanged source.', 'A new extraction attempt started; prior failure remains auditable.', 'Evidence filed without creating an activity.']
  },
  harvestsale: {
    kicker: 'Multi-outcome proposal', title: 'Harvested 1,850 kg and sold it for Rp4,347,500.',
    summary: 'Because the source explicitly reports both events, Sekebun may propose an operation and a financial record in one packet.',
    source: 'Harvest + sale + unpaid', proposal: 'Harvest operation + receivable', boundary: 'Payment received',
    decision: 'Keep or remove either outcome, then confirm together', actions: ['Keep both outcomes', 'Remove sale', 'Remove harvest'],
    results: ['Two linked records ready for one atomic confirmation.', 'Only the harvest operation remains; confirmation count changed to one.', 'Only the receivable remains; no harvest record will be created.']
  },
  nofarm: {
    kicker: 'No silent default', title: 'The evidence was captured before a farm was created.',
    summary: 'Source safety must not depend on onboarding completion. Unassigned is safer than routing to an invented first farm.',
    source: 'Original note stored locally', proposal: 'Unassigned evidence', boundary: 'Any farm or block',
    decision: 'Add a farm, choose later, or file generally', actions: ['Add a farm', 'Choose later', 'File generally'],
    results: ['Small farm-setup sheet opened; evidence remains in place.', 'Item remains discoverable in Inbox without changing metrics.', 'Evidence filed generally with no farm record.']
  },
  crossfarm: {
    kicker: 'Routing integrity block', title: 'Block D does not belong to the selected farm.',
    summary: 'The trusted model rejects the combination before any record is written. UI filtering is helpful but never the only guard.',
    source: 'Kebun Utara selected', proposal: 'Block D from Kebun Keluarga', boundary: 'Cross-farm confirmation',
    decision: 'Select an eligible area or change farm', actions: ['Choose eligible area', 'Change farm', 'File unresolved'],
    results: ['Area picker filtered to Kebun Utara only.', 'Farm picker opened; no prior choice is silently retained.', 'Evidence filed unresolved; zero metrics changed.']
  },
  conflict: {
    kicker: 'Contradictory evidence', title: 'The receipt says Rp6,900,000; line-item arithmetic says Rp6,840,000.',
    summary: 'Sekebun displays both values with their origins. Trusted arithmetic is labelled; the owner resolves the business fact.',
    source: 'Printed total · Rp6,900,000', proposal: 'Calculated total · Rp6,840,000', boundary: 'Which amount is correct',
    decision: 'Choose source total, calculated total, or leave unresolved', actions: ['Use source total', 'Use calculated total', 'Leave unresolved'],
    results: ['Rp6,900,000 selected and labelled user-confirmed.', 'Rp6,840,000 selected and labelled calculated plus user-confirmed.', 'Expense remains unconfirmed; evidence stays searchable.']
  }
};

function showView(id) {
  tabs.forEach((tab) => {
    const selected = tab.dataset.view === id;
    tab.classList.toggle('is-active', selected);
    tab.setAttribute('aria-selected', String(selected));
  });
  views.forEach((view) => {
    const selected = view.id === id;
    view.classList.toggle('is-active', selected);
    view.setAttribute('aria-hidden', String(!selected));
  });
  window.scrollTo({ top: 0, behavior: 'smooth' });
}

tabs.forEach((tab) => tab.addEventListener('click', () => showView(tab.dataset.view)));

document.querySelectorAll('[data-go]').forEach((control) => {
  control.addEventListener('click', () => {
    showView('journey');
    window.setTimeout(() => {
      document.getElementById(control.dataset.go)?.scrollIntoView({ behavior: 'smooth', block: 'center', inline: 'center' });
    }, 30);
  });
});

document.querySelectorAll('[data-view]').forEach((control) => {
  if (control.classList.contains('view-tab')) return;
  control.addEventListener('click', () => {
    showView(control.dataset.view);
    if (control.dataset.case) {
      window.setTimeout(() => document.getElementById(control.dataset.case)?.scrollIntoView({ behavior: 'smooth', block: 'center' }), 30);
    }
  });
});

document.querySelectorAll('[data-dismiss]').forEach((control) => {
  control.addEventListener('click', () => {
    const screen = control.closest('.screen');
    screen.querySelector('.dismissed-toast')?.remove();
    const message = document.createElement('div');
    message.className = 'dismissed-toast';
    message.setAttribute('role', 'status');
    message.textContent = 'Closed · processing continues in Inbox';
    screen.appendChild(message);
    window.setTimeout(() => message.remove(), 2200);
  });
});

document.querySelectorAll('[data-destination]').forEach((control) => {
  control.addEventListener('click', () => {
    document.querySelectorAll('[data-destination]').forEach((row) => {
      row.classList.toggle('selected', row === control);
      if (row !== control) row.querySelector('svg')?.remove();
    });
    if (!control.querySelector('svg')) {
      control.insertAdjacentHTML('beforeend', '<svg><use href="#i-check"/></svg>');
    }
    const isUnresolved = control.dataset.destination === 'Unresolved';
    document.getElementById('review-destination').textContent = control.dataset.breadcrumb;
    document.getElementById('review-outcomes').classList.toggle('is-file-only', isUnresolved);
    document.getElementById('review-outcomes-title').textContent = isUnresolved ? 'What will happen' : 'What will be saved';
    document.getElementById('review-provenance').querySelector('span').textContent = isUnresolved
      ? 'Evidence stays searchable. No farm record or metric will be created yet.'
      : 'Original WhatsApp screenshot linked to both records.';
    document.getElementById('review-confirm-button').textContent = isUnresolved ? 'File evidence for later' : 'Confirm 2 records';
    document.getElementById('confirmation-title').textContent = isUnresolved ? 'Filed for later' : `Saved to ${control.dataset.destination}`;
    document.getElementById('confirmation-subtitle').textContent = isUnresolved ? 'No destination · No farm metrics changed' : 'Kebun Keluarga · Oil palm';
    document.getElementById('confirmation-sale-row').style.display = isUnresolved ? 'none' : 'flex';
    document.getElementById('confirmation-finance-row').style.display = isUnresolved ? 'none' : 'flex';
    document.getElementById('confirmation-count').textContent = isUnresolved ? 'Evidence filed' : '2 records saved';
    document.getElementById('confirmation-provenance').querySelector('span').textContent = isUnresolved
      ? 'The original evidence remains searchable and can be routed later.'
      : 'Both records link to the original evidence.';
    document.getElementById('confirmation-primary').textContent = isUnresolved ? 'View filed evidence' : `View ${control.dataset.destination}`;
  });
});

const appearanceToggle = document.getElementById('appearance-toggle');
appearanceToggle.addEventListener('click', () => {
  const dark = document.body.classList.toggle('dark-mode');
  appearanceToggle.setAttribute('aria-pressed', String(dark));
  appearanceToggle.textContent = dark ? 'Light preview' : 'Dark preview';
});

let activeRecoveryCase = 'fertilizer';
const recoveryFields = {
  kicker: document.getElementById('case-workbench-kicker'),
  title: document.getElementById('case-workbench-title'),
  summary: document.getElementById('case-workbench-summary'),
  source: document.getElementById('case-source'),
  proposal: document.getElementById('case-proposal'),
  boundary: document.getElementById('case-boundary'),
  decision: document.getElementById('case-decision')
};
const recoveryButtons = ['primary', 'secondary', 'tertiary'].map((id) => document.getElementById(`case-action-${id}`));
const recoveryResult = document.getElementById('case-action-result')?.querySelector('span');

function showRecoveryCase(id) {
  const item = recoveryCases[id];
  if (!item) return;
  activeRecoveryCase = id;
  Object.entries(recoveryFields).forEach(([key, node]) => { if (node) node.textContent = item[key]; });
  recoveryButtons.forEach((button, index) => { if (button) button.textContent = item.actions[index]; });
  if (recoveryResult) recoveryResult.textContent = 'Select a recovery action to see the truthful result.';
  document.querySelectorAll('[data-case-id]').forEach((card) => {
    const selected = card.dataset.caseId === id;
    card.classList.toggle('is-selected', selected);
    card.setAttribute('aria-pressed', String(selected));
  });
}

document.querySelectorAll('[data-case-id]').forEach((card) => card.addEventListener('click', () => showRecoveryCase(card.dataset.caseId)));
recoveryButtons.forEach((button, index) => button?.addEventListener('click', () => {
  if (recoveryResult) recoveryResult.textContent = recoveryCases[activeRecoveryCase].results[index];
}));
