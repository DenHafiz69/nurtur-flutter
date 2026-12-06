(() => {
  const html = document.documentElement;
  const header = document.getElementById('site-header');
  const toast = document.getElementById('toast');
  let toastTimer = null;

  function showToast(message) {
    toast.textContent = message;
    toast.hidden = false;
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => {
      toast.hidden = true;
    }, 4500);
  }

  // Scrolled header separation
  function updateHeader() {
    header.classList.toggle('is-scrolled', window.scrollY > 12);
  }
  window.addEventListener('scroll', updateHeader, { passive: true });
  updateHeader();

  // Day / Night theme toggle
  document.querySelectorAll('input[name="theme"]').forEach((input) => {
    input.addEventListener('change', () => {
      html.setAttribute('data-theme', input.value);
    });
  });

  // Mock store buttons
  document.querySelectorAll('[data-store]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const store = btn.getAttribute('data-store');
      showToast(`Nurtur for ${store} is coming soon. Follow progress on GitHub.`);
    });
  });

  // Interactive 3 a.m. nursing timer preview
  const timerDisplay = document.getElementById('timer-display');
  const timerSub = document.getElementById('timer-sub');
  const statusText = document.getElementById('preview-status-text');
  const statFeed = document.getElementById('stat-feed');
  const statDiaper = document.getElementById('stat-diaper');
  const statSleep = document.getElementById('stat-sleep');
  const btnLeft = document.getElementById('btn-left');
  const btnRight = document.getElementById('btn-right');
  const btnStop = document.getElementById('btn-stop');
  const btnSleep = document.getElementById('btn-sleep');

  let activeSide = null;
  let startedAt = null;
  let elapsedBefore = 0;
  let tickInterval = null;
  let isSleeping = false;

  function formatDuration(totalSeconds) {
    const mins = Math.floor(totalSeconds / 60);
    const secs = totalSeconds % 60;
    return `${String(mins).padStart(2, '0')}:${String(secs).padStart(2, '0')}`;
  }

  function renderTimer() {
    const runningSecs = startedAt ? Math.floor((Date.now() - startedAt) / 1000) : 0;
    timerDisplay.textContent = formatDuration(elapsedBefore + runningSecs);
  }

  function startOrSwitch(side) {
    if (activeSide === side) {
      return;
    }
    if (startedAt) {
      elapsedBefore += Math.floor((Date.now() - startedAt) / 1000);
    }
    activeSide = side;
    startedAt = Date.now();
    btnLeft.classList.toggle('is-active', side === 'Left');
    btnRight.classList.toggle('is-active', side === 'Right');
    btnStop.hidden = false;
    timerSub.textContent = `Nursing on ${side} side`;
    statusText.textContent = `Active: ${side} side`;
    statFeed.textContent = 'Nursing now';
    clearInterval(tickInterval);
    renderTimer();
    tickInterval = setInterval(renderTimer, 1000);
  }

  btnLeft.addEventListener('click', () => startOrSwitch('Left'));
  btnRight.addEventListener('click', () => startOrSwitch('Right'));

  btnStop.addEventListener('click', () => {
    clearInterval(tickInterval);
    const nextSide = activeSide === 'Left' ? 'Right' : 'Left';
    activeSide = null;
    startedAt = null;
    elapsedBefore = 0;
    btnLeft.classList.remove('is-active');
    btnRight.classList.remove('is-active');
    btnStop.hidden = true;
    timerDisplay.textContent = '00:00';
    timerSub.textContent = `Saved locally. Start on ${nextSide} next.`;
    statusText.textContent = `Ready on ${nextSide} next`;
    statFeed.textContent = 'Just now';
    showToast('Feed logged locally in SQLite.');
  });

  // Quick diaper preview
  document.querySelectorAll('[data-diaper]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const kind = btn.getAttribute('data-diaper');
      statDiaper.textContent = `${kind}, just now`;
      showToast(`${kind} diaper logged. Undo available for 8 seconds in the app.`);
    });
  });

  // Quick sleep toggle
  btnSleep.addEventListener('click', () => {
    isSleeping = !isSleeping;
    btnSleep.classList.toggle('is-active', isSleeping);
    btnSleep.textContent = isSleeping ? 'Wake up' : 'Start sleep';
    statSleep.textContent = isSleeping ? 'Sleeping now' : 'Just woke up';
    showToast(isSleeping ? 'Sleep timer started.' : 'Sleep session saved locally.');
  });

  // Mascot switcher in preview card (Pip / Miko)
  const btnMascot = document.getElementById('btn-mascot');
  const previewMascotImg = document.getElementById('preview-mascot-img');
  let activeMascot = 'pip';
  if (btnMascot && previewMascotImg) {
    btnMascot.addEventListener('click', () => {
      activeMascot = activeMascot === 'pip' ? 'miko' : 'pip';
      previewMascotImg.src = `assets/${activeMascot}.jpg`;
      previewMascotImg.alt = activeMascot === 'pip' ? 'Pip mascot' : 'Miko calico cat mascot';
      showToast(`Companion switched to ${activeMascot === 'pip' ? 'Pip' : 'Miko'}.`);
    });
  }

  // Feeding mode preview
  const modeDescriptions = {
    direct: 'Shows the Left and Right nursing timer, quick diaper actions, and sleep tracker. Bottles and pumping stay tucked away.',
    hybrid: 'Keeps the Left and Right nursing timer alongside one-tap bottle presets and quick pumping logs.',
    pump: 'Replaces the nursing timer with quick bottle volume presets and pumping duration or output logging.'
  };
  const modeOutput = document.getElementById('mode-description');
  document.querySelectorAll('input[name="feeding-mode"]').forEach((input) => {
    input.addEventListener('change', () => {
      modeOutput.textContent = modeDescriptions[input.value];
    });
  });
})();
