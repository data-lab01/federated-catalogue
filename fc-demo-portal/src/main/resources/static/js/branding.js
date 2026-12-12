/*
 * ---license-start
 * fc-demo-portal
 * ---
 * Copyright (c) 2022 - 2026 Contributors to the Eclipse Foundation
 * ---
 * See the NOTICE file(s) distributed with this work for additional
 * information regarding copyright ownership.
 *
 * This program and the accompanying materials are made available under the
 * terms of the Apache License, Version 2.0 which is available at
 * https://www.apache.org/licenses/LICENSE-2.0.
 *
 * SPDX-License-Identifier: Apache-2.0
 * ---license-end
 */

/*
 * Applies the deploy-time branding from GET /branding to the page.
 *
 * Markup hooks:
 *   data-brand="name|organisation|tagline|footerText|credit" -> text content (never HTML)
 *   data-brand-logo                                    -> <img>, shown only when a logo is configured
 *   data-brand-icon                                    -> fallback icon, hidden when a logo is shown
 *   data-brand-support                                 -> <a>, shown only when a support URL is configured
 *   data-brand-hide-empty                              -> element hidden when its text value is empty
 * The server validates colours and URLs; values are applied defensively here too.
 */
(function () {
  'use strict';

  var HEX = /^#[0-9a-fA-F]{6}$/;

  function darken(hex, factor) {
    var n = parseInt(hex.slice(1), 16);
    var r = Math.round(((n >> 16) & 255) * factor);
    var g = Math.round(((n >> 8) & 255) * factor);
    var b = Math.round((n & 255) * factor);
    return '#' + ((1 << 24) | (r << 16) | (g << 8) | b).toString(16).slice(1);
  }

  function each(selector, fn) {
    Array.prototype.forEach.call(document.querySelectorAll(selector), fn);
  }

  function reveal() {
    document.documentElement.setAttribute('data-branded', 'true');
  }

  function apply(b) {
    document.documentElement.classList.add('brand-applying');
    var root = document.documentElement.style;
    if (HEX.test(b.primaryColour)) {
      root.setProperty('--brand-primary', b.primaryColour);
      root.setProperty('--brand-primary-dark', darken(b.primaryColour, 0.78));
    }
    if (HEX.test(b.accentColour)) {
      root.setProperty('--brand-accent', b.accentColour);
    }

    each('[data-brand]', function (el) {
      var value = b[el.getAttribute('data-brand')] || '';
      el.textContent = value;
      if (el.hasAttribute('data-brand-hide-empty')) {
        el.style.display = value ? '' : 'none';
      }
    });

    var hasLogo = typeof b.logoUrl === 'string' && b.logoUrl.length > 0;
    each('[data-brand-logo]', function (img) {
      if (hasLogo) {
        img.src = b.logoUrl;
        img.alt = b.organisation || b.name || '';
        img.style.display = '';
      } else {
        img.style.display = 'none';
      }
    });
    each('[data-brand-icon]', function (el) {
      el.style.display = hasLogo ? 'none' : '';
    });

    each('[data-brand-support]', function (a) {
      if (b.supportUrl) {
        a.href = b.supportUrl;
        a.style.display = '';
      } else {
        a.style.display = 'none';
      }
    });

    if (b.name) {
      document.title = b.organisation ? b.name + ' · ' + b.organisation : b.name;
    }
    reveal();
    // Re-enable transitions once the new colours are painted.
    requestAnimationFrame(function () {
      requestAnimationFrame(function () { document.documentElement.classList.remove('brand-applying'); });
    });
  }

  // Never leave the page hidden: reveal with the neutral defaults if branding is slow or fails.
  setTimeout(reveal, 1500);

  fetch('/branding', { credentials: 'same-origin', headers: { 'Accept': 'application/json' } })
    .then(function (r) { return r.ok ? r.json() : null; })
    .then(function (b) { if (b) { apply(b); } else { reveal(); } })
    .catch(reveal);
}());
