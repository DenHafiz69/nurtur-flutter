(() => {
  const html = document.documentElement;
  const header = document.getElementById('site-header');
  const toast = document.getElementById('toast');
  const prefersReducedMotion = window.matchMedia(
    '(prefers-reduced-motion: reduce)'
  ).matches;
  const hasGsap = typeof window.gsap !== 'undefined';
  let toastTimer = null;

  function showToast(message) {
    toast.textContent = message;
    toast.hidden = false;
    if (hasGsap && !prefersReducedMotion) {
      window.gsap.killTweensOf(toast);
      window.gsap.fromTo(
        toast,
        { y: 18, opacity: 0, scale: 0.96 },
        { y: 0, opacity: 1, scale: 1, duration: 0.28, ease: 'power3.out' }
      );
    }
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => {
      if (hasGsap && !prefersReducedMotion) {
        window.gsap.to(toast, {
          y: 12,
          opacity: 0,
          duration: 0.2,
          ease: 'power2.in',
          onComplete: () => {
            toast.hidden = true;
          },
        });
      } else {
        toast.hidden = true;
      }
    }, 4200);
  }

  function pulseElement(el) {
    if (!el || !hasGsap || prefersReducedMotion) return;
    window.gsap.fromTo(
      el,
      { scale: 0.96 },
      { scale: 1, duration: 0.32, ease: 'back.out(2.2)', clearProps: 'transform' }
    );
  }

  // Scrolled header separation
  function updateHeader() {
    if (!header) return;
    header.classList.toggle('is-scrolled', window.scrollY > 12);
  }
  window.addEventListener('scroll', updateHeader, { passive: true });
  updateHeader();

  // Day / Night theme toggle (persisted across / and /privacy)
  try {
    const savedTheme = window.localStorage.getItem('nurtur-theme');
    if (savedTheme === 'day' || savedTheme === 'night') {
      html.setAttribute('data-theme', savedTheme);
      const savedInput = document.querySelector(
        `input[name="theme"][value="${savedTheme}"]`
      );
      if (savedInput) savedInput.checked = true;
    }
  } catch (_) {
    // Ignore storage errors in private browsing contexts
  }

  function applyTheme(nextTheme) {
    html.setAttribute('data-theme', nextTheme);
    const matchingInput = document.querySelector(
      `input[name="theme"][value="${nextTheme}"]`
    );
    if (matchingInput) matchingInput.checked = true;
    try {
      window.localStorage.setItem('nurtur-theme', nextTheme);
    } catch (_) {
      // Ignore storage errors
    }
    const stage = document.querySelector('.device-stage');
    pulseElement(stage);
  }

  document.querySelectorAll('input[name="theme"]').forEach((input) => {
    input.addEventListener('change', () => applyTheme(input.value));
  });

  const btnDeviceTheme = document.getElementById('btn-device-theme');
  if (btnDeviceTheme) {
    btnDeviceTheme.addEventListener('click', () => {
      const current = html.getAttribute('data-theme') === 'night' ? 'night' : 'day';
      applyTheme(current === 'night' ? 'day' : 'night');
    });
  }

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
  const statFeedSub = document.getElementById('stat-feed-sub');
  const statDiaper = document.getElementById('stat-diaper');
  const statDiaperSub = document.getElementById('stat-diaper-sub');
  const statSleep = document.getElementById('stat-sleep');
  const statSleepSub = document.getElementById('stat-sleep-sub');
  const tileSleep = document.getElementById('tile-sleep');
  const bfCount = document.getElementById('bf-count');
  const bfTotal = document.getElementById('bf-total');
  const bfLeft = document.getElementById('bf-left');
  const bfRight = document.getElementById('bf-right');
  const todaySummaryLine = document.getElementById('today-summary-line');
  const deviceTimeline = document.getElementById('device-timeline');
  const btnLeft = document.getElementById('btn-left');
  const btnRight = document.getElementById('btn-right');
  const btnStop = document.getElementById('btn-stop');
  const btnSleep = document.getElementById('btn-sleep');

  let activeSide = null;
  let startedAt = null;
  let elapsedBefore = 0;
  let tickInterval = null;
  let isSleeping = false;
  let demoFeedCount = 2;
  let demoLeftMin = 5;
  let demoRightMin = 6;
  let demoDiaperCount = 1;

  function formatNowClock() {
    return new Date().toLocaleTimeString([], {
      hour: 'numeric',
      minute: '2-digit',
    });
  }

  function prependTimelineRow(type, title, subtitle) {
    if (!deviceTimeline) return;
    const row = document.createElement('div');
    row.className = 'timeline-row';
    const isFeed = type === 'feed';
    row.innerHTML = `
      <span class="timeline-badge ${isFeed ? 'timeline-badge-feed' : 'timeline-badge-diaper'}" aria-hidden="true">
        <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
          ${isFeed ? '<path d="M12 2.69l5.66 5.66a8 8 0 1 1-11.31 0z"/>' : '<path d="M4 7h16v3a8 8 0 0 1-16 0V7z"/>'}
        </svg>
      </span>
      <div class="timeline-body">
        <strong>${formatNowClock()} &middot; ${title}</strong>
        <span>${subtitle}</span>
      </div>
    `;
    deviceTimeline.prepend(row);
    while (deviceTimeline.children.length > 3) {
      deviceTimeline.lastElementChild.remove();
    }
    pulseElement(row);
  }

  function formatDuration(totalSeconds) {
    const mins = Math.floor(totalSeconds / 60);
    const secs = totalSeconds % 60;
    return `${String(mins).padStart(2, '0')}:${String(secs).padStart(2, '0')}`;
  }

  function renderTimer() {
    const runningSecs = startedAt
      ? Math.floor((Date.now() - startedAt) / 1000)
      : 0;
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
    statusText.textContent = `Nursing now · ${side} side`;
    statFeed.textContent = 'Nursing';
    if (statFeedSub) statFeedSub.textContent = `${side} side`;
    pulseElement(statFeed.closest('.status-tile'));
    clearInterval(tickInterval);
    renderTimer();
    tickInterval = setInterval(renderTimer, 1000);
  }

  if (
    timerDisplay &&
    timerSub &&
    statusText &&
    statFeed &&
    btnLeft &&
    btnRight &&
    btnStop
  ) {
    btnLeft.addEventListener('click', () => startOrSwitch('Left'));
    btnRight.addEventListener('click', () => startOrSwitch('Right'));

    btnStop.addEventListener('click', () => {
      clearInterval(tickInterval);
      const finishedSide = activeSide || 'Left';
      const nextSide = finishedSide === 'Left' ? 'Right' : 'Left';
      const runningSecs = startedAt
        ? Math.floor((Date.now() - startedAt) / 1000)
        : 0;
      const loggedMin = Math.max(1, Math.round((elapsedBefore + runningSecs) / 60));
      activeSide = null;
      startedAt = null;
      elapsedBefore = 0;
      btnLeft.classList.remove('is-active');
      btnRight.classList.remove('is-active');
      btnStop.hidden = true;
      timerDisplay.textContent = '00:00';
      timerSub.textContent = `Saved locally. Start on ${nextSide} next.`;
      statusText.textContent = `Last: ${finishedSide} · Just now`;
      statFeed.textContent = 'Just now';
      if (statFeedSub) statFeedSub.textContent = `${finishedSide} side`;

      demoFeedCount += 1;
      if (finishedSide === 'Left') {
        demoLeftMin += loggedMin;
      } else {
        demoRightMin += loggedMin;
      }
      if (bfCount) bfCount.textContent = String(demoFeedCount);
      if (bfLeft) bfLeft.textContent = `${demoLeftMin}m`;
      if (bfRight) bfRight.textContent = `${demoRightMin}m`;
      if (bfTotal) bfTotal.textContent = `${demoLeftMin + demoRightMin}m`;
      prependTimelineRow(
        'feed',
        'Nursed',
        `${finishedSide[0]} ${loggedMin}m`
      );
      pulseElement(statFeed.closest('.status-tile'));
      showToast('Feed logged locally in SQLite.');
    });
  }

  // Quick diaper preview
  if (statDiaper) {
    document.querySelectorAll('[data-diaper]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const kind = btn.getAttribute('data-diaper');
        statDiaper.textContent = 'Just now';
        if (statDiaperSub) statDiaperSub.textContent = kind;
        demoDiaperCount += 1;
        if (todaySummaryLine) {
          todaySummaryLine.textContent = `${demoDiaperCount} ${demoDiaperCount === 1 ? 'diaper' : 'diapers'} · 0m sleep`;
        }
        prependTimelineRow('diaper', `${kind} diaper`, 'Logged locally');
        pulseElement(statDiaper.closest('.status-tile'));
        showToast(`${kind} diaper logged. Undo available for 8 seconds in the app.`);
      });
    });
  }

  // Quick sleep toggle
  if (btnSleep && statSleep) {
    btnSleep.addEventListener('click', () => {
      isSleeping = !isSleeping;
      btnSleep.classList.toggle('is-active', isSleeping);
      btnSleep.textContent = isSleeping ? 'Wake up' : 'Start sleep';
      statSleep.textContent = isSleeping ? 'Sleeping' : 'Awake';
      if (statSleepSub) {
        statSleepSub.textContent = isSleeping ? 'Just started' : 'Just woke up';
      }
      if (tileSleep) tileSleep.classList.toggle('is-sleeping', isSleeping);
      pulseElement(statSleep.closest('.status-tile'));
      showToast(isSleeping ? 'Sleep timer started.' : 'Sleep session saved locally.');
    });
  }

  // Mascot switcher in preview card (Pip / Miko)
  const btnMascot = document.getElementById('btn-mascot');
  const previewMascotImg = document.getElementById('preview-mascot-img');
  let activeMascot = 'pip';
  if (btnMascot && previewMascotImg) {
    btnMascot.addEventListener('click', () => {
      activeMascot = activeMascot === 'pip' ? 'miko' : 'pip';
      previewMascotImg.src = `assets/${activeMascot}.jpg`;
      previewMascotImg.alt =
        activeMascot === 'pip' ? 'Pip mascot' : 'Miko calico cat mascot';
      if (hasGsap && !prefersReducedMotion) {
        window.gsap.fromTo(
          btnMascot,
          { scale: 0.82, rotate: -8 },
          {
            scale: 1,
            rotate: 0,
            duration: 0.42,
            ease: 'back.out(2.2)',
            clearProps: 'transform',
          }
        );
      }
      showToast(
        `Companion switched to ${activeMascot === 'pip' ? 'Pip' : 'Miko'}.`
      );
    });
  }

  // Feeding mode preview
  const modeDescriptions = {
    direct:
      'Shows the Left and Right nursing timer, quick diaper actions, and sleep tracker. Bottles and pumping stay tucked away.',
    hybrid:
      'Keeps the Left and Right nursing timer alongside one-tap bottle presets and quick pumping logs.',
    pump: 'Replaces the nursing timer with quick bottle volume presets and pumping duration or output logging.',
  };
  const modeOutput = document.getElementById('mode-description');
  if (modeOutput) {
    document.querySelectorAll('input[name="feeding-mode"]').forEach((input) => {
      input.addEventListener('change', () => {
        modeOutput.textContent = modeDescriptions[input.value];
        if (hasGsap && !prefersReducedMotion) {
          window.gsap.fromTo(
            modeOutput,
            { y: 6, opacity: 0 },
            { y: 0, opacity: 1, duration: 0.24, ease: 'power2.out' }
          );
        }
      });
    });
  }

  // ---------------------------------------------------------------------------
  // GSAP + ScrollTrigger Motion Choreography (honors prefers-reduced-motion)
  // ---------------------------------------------------------------------------
  if (hasGsap && typeof window.ScrollTrigger !== 'undefined') {
    const { gsap, ScrollTrigger } = window;
    gsap.registerPlugin(ScrollTrigger);

    const mm = gsap.matchMedia();
    mm.add('(prefers-reduced-motion: no-preference)', () => {
      // 1. Opening hero staggered choreography
      const heroTl = gsap.timeline({
        defaults: { ease: 'power3.out', clearProps: 'transform,opacity' },
      });

      heroTl
        .from('.hero h1', { y: 26, opacity: 0, duration: 0.65 })
        .from('.hero-sub', { y: 18, opacity: 0, duration: 0.5 }, '-=0.42')
        .from(
          '.store-actions .store-btn',
          { y: 16, opacity: 0, duration: 0.45, stagger: 0.08 },
          '-=0.32'
        )
        .from(
          '.device-stage',
          { y: 34, opacity: 0, scale: 0.97, duration: 0.7 },
          '-=0.35'
        )
        .from(
          '.status-tile',
          { y: 14, opacity: 0, duration: 0.4, stagger: 0.07 },
          '-=0.4'
        );

      // 2. Features section reveal
      gsap.from('#features .section-head > *', {
        y: 22,
        opacity: 0,
        duration: 0.55,
        stagger: 0.1,
        ease: 'power3.out',
        clearProps: 'transform,opacity',
        scrollTrigger: {
          trigger: '#features',
          start: 'top 80%',
          once: true,
        },
      });

      gsap.from('.feature-item', {
        y: 26,
        opacity: 0,
        duration: 0.55,
        stagger: 0.09,
        ease: 'power3.out',
        clearProps: 'transform,opacity',
        scrollTrigger: {
          trigger: '.feature-grid',
          start: 'top 82%',
          once: true,
        },
      });

      gsap.from('.adaptive-block', {
        y: 28,
        opacity: 0,
        duration: 0.65,
        ease: 'power3.out',
        clearProps: 'transform,opacity',
        scrollTrigger: {
          trigger: '.adaptive-block',
          start: 'top 84%',
          once: true,
        },
      });

      // 4. Local-first architecture rows
      gsap.from('#privacy .section-head > *', {
        y: 22,
        opacity: 0,
        duration: 0.55,
        stagger: 0.1,
        ease: 'power3.out',
        clearProps: 'transform,opacity',
        scrollTrigger: {
          trigger: '#privacy',
          start: 'top 80%',
          once: true,
        },
      });

      gsap.from('.arch-row', {
        x: -20,
        opacity: 0,
        duration: 0.55,
        stagger: 0.12,
        ease: 'power3.out',
        clearProps: 'transform,opacity',
        scrollTrigger: {
          trigger: '.architecture-list',
          start: 'top 82%',
          once: true,
        },
      });

      // 5. Open source section & Pip/Miko figurine spring entrance
      gsap.from('.open-source-copy > *', {
        y: 22,
        opacity: 0,
        duration: 0.55,
        stagger: 0.1,
        ease: 'power3.out',
        clearProps: 'transform,opacity',
        scrollTrigger: {
          trigger: '#open-source',
          start: 'top 80%',
          once: true,
        },
      });

      gsap.from('.mascot-figure', {
        y: 28,
        scale: 0.9,
        opacity: 0,
        duration: 0.7,
        stagger: 0.14,
        ease: 'back.out(1.6)',
        clearProps: 'transform,opacity',
        scrollTrigger: {
          trigger: '.mascot-duo',
          start: 'top 84%',
          once: true,
        },
      });

      // Subtle tactile hover lift on Pip & Miko figurine cards
      document.querySelectorAll('.mascot-art').forEach((art, idx) => {
        const tilt = idx === 0 ? -3 : 3;
        art.addEventListener('pointerenter', () => {
          gsap.to(art, {
            y: -6,
            rotate: tilt,
            scale: 1.03,
            duration: 0.28,
            ease: 'power2.out',
          });
        });
        art.addEventListener('pointerleave', () => {
          gsap.to(art, {
            y: 0,
            rotate: 0,
            scale: 1,
            duration: 0.35,
            ease: 'power3.out',
          });
        });
      });
    });
  }
})();
