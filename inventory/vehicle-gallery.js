(() => {
  const main = document.querySelector('[data-gallery-main]');
  const viewer = document.querySelector('.photo-viewer');
  if (!main || !viewer || typeof viewer.showModal !== 'function') return;

  const photos = [...document.querySelectorAll('.gallery-grid a')];
  if (!photos.length) return;
  const opener = main.querySelector('[data-gallery-open]');
  const mainImage = opener.querySelector('img');
  const largeImage = viewer.querySelector('img');
  let index = 0;
  let returnFocus;
  let scroll;

  function render() {
    const photo = photos[index];
    const thumbnail = photo.querySelector('img');
    const alt = thumbnail.alt;
    opener.href = photo.href;
    if (!viewer.open) updateMain(thumbnail);
    mainImage.alt = alt;
    if (viewer.open) {
      largeImage.src = photo.href;
      largeImage.alt = alt;
    }
    for (const region of [main, viewer]) {
      region.querySelector('output').textContent = `${index + 1} / ${photos.length}`;
    }
  }

  function updateMain(thumbnail) {
    for (const attribute of ['srcset', 'src', 'width', 'height']) {
      const value = thumbnail.getAttribute(attribute);
      if (value === null) mainImage.removeAttribute(attribute);
      else if (mainImage.getAttribute(attribute) !== value) mainImage.setAttribute(attribute, value);
    }
  }

  function step(delta) {
    index = (index + delta + photos.length) % photos.length;
    render();
  }

  function open(event, selected) {
    if (event.defaultPrevented || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    returnFocus = event.currentTarget;
    scroll = [window.scrollX, window.scrollY];
    index = selected;
    viewer.showModal();
    document.documentElement.classList.add('photo-viewer-open');
    render();
  }

  opener.addEventListener('click', event => open(event, index));
  photos.forEach((photo, selected) => photo.addEventListener('click', event => open(event, selected)));
  viewer.querySelector('[data-gallery-close]').addEventListener('click', () => viewer.close());
  viewer.addEventListener('close', () => {
    if (viewer.open) return;
    render();
    document.documentElement.classList.remove('photo-viewer-open');
    returnFocus.focus({ preventScroll: true });
    window.scrollTo(...scroll);
  });

  for (const region of [main, viewer]) {
    for (const button of region.querySelectorAll('[data-gallery-step]')) {
      button.hidden = photos.length < 2;
      button.addEventListener('click', () => step(Number(button.dataset.galleryStep)));
    }
    region.addEventListener('keydown', event => {
      if (photos.length < 2 || !['ArrowLeft', 'ArrowRight'].includes(event.key)) return;
      event.preventDefault();
      step(event.key === 'ArrowRight' ? 1 : -1);
    });
  }

  function enableSwipe(surface) {
    let start;
    let suppressClick = false;
    surface.addEventListener('pointerdown', event => {
      suppressClick = false;
      if (event.pointerType === 'touch' && event.isPrimary) {
        start = { id: event.pointerId, x: event.clientX, y: event.clientY };
      }
    });
    surface.addEventListener('pointercancel', () => { start = null; });
    surface.addEventListener('pointerup', event => {
      if (!start || start.id !== event.pointerId) return;
      const dx = event.clientX - start.x;
      const dy = event.clientY - start.y;
      start = null;
      if (Math.abs(dx) < 42 || Math.abs(dx) <= Math.abs(dy) * 1.3) return;
      suppressClick = true;
      step(dx < 0 ? 1 : -1);
    });
    surface.addEventListener('click', event => {
      if (!suppressClick || !event.detail) return;
      suppressClick = false;
      event.preventDefault();
      event.stopImmediatePropagation();
    }, true);
  }

  if (photos.length > 1) {
    enableSwipe(opener);
    enableSwipe(largeImage);
  }
  main.querySelector('output').hidden = false;
  main.querySelector('output').textContent = `1 / ${photos.length}`;
})();
