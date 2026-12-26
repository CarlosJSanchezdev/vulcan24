/* Aviso de consentimiento de cookies.
 *
 * - Guarda la elección en localStorage (`cookie_consent` = 'accepted' | 'rejected').
 * - Expone `window.__cookieConsent` y dispara `cookie-consent-changed` para que la
 *   analítica (futura) cargue solo tras aceptar.
 * - La página /legal/cookies permite cambiar la preferencia (borra la clave y recarga).
 */
(function () {
  var KEY = 'cookie_consent';

  function read() {
    try {
      return window.localStorage.getItem(KEY);
    } catch (e) {
      return null;
    }
  }

  function write(value) {
    try {
      window.localStorage.setItem(KEY, value);
    } catch (e) {
      /* modo privado: se aplica solo a esta visita */
    }
    window.__cookieConsent = value;
    try {
      document.dispatchEvent(
        new CustomEvent('cookie-consent-changed', { detail: { value: value } })
      );
    } catch (e) {
      /* navegadores sin CustomEvent */
    }
  }

  function buildBanner() {
    var banner = document.createElement('div');
    banner.id = 'cookie-consent-banner';
    banner.setAttribute('role', 'dialog');
    banner.setAttribute('aria-label', 'Aviso de cookies');
    banner.setAttribute('aria-live', 'polite');
    banner.innerHTML =
      '<p>Usamos cookies necesarias para mantener tu sesión y tu preferencia. ' +
      'Con tu permiso, también mediremos el uso para mejorar el servicio. ' +
      '<a href="/legal/cookies">Más información</a>.</p>' +
      '<div class="cookie-actions">' +
      '<button type="button" id="cookie-reject">Rechazar</button>' +
      '<button type="button" class="primary" id="cookie-accept">Aceptar</button>' +
      '</div>';

    document.body.appendChild(banner);

    function close(value) {
      write(value);
      banner.parentNode.removeChild(banner);
    }

    banner.querySelector('#cookie-accept').addEventListener('click', function () {
      close('accepted');
    });
    banner.querySelector('#cookie-reject').addEventListener('click', function () {
      close('rejected');
    });
  }

  function start() {
    window.__cookieConsent = read();
    if (window.__cookieConsent) return; // ya eligió
    buildBanner();
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', start);
  } else {
    start();
  }
})();
