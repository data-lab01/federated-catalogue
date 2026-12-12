package eu.xfsc.fc.demo.controller;

/*-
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

import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.Map;

import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

import eu.xfsc.fc.demo.config.BrandingProperties;
import lombok.RequiredArgsConstructor;

/**
 * Serves the portal branding to the static pages. Public, because the login page needs it before
 * anyone has signed in; it exposes presentation settings only.
 */
@RestController
@RequiredArgsConstructor
public class BrandingController {

  private final BrandingProperties branding;

  @GetMapping("/branding")
  public ResponseEntity<Map<String, String>> getBranding() {
    Map<String, String> body = new LinkedHashMap<>();
    body.put("name", branding.getName());
    body.put("organisation", branding.getOrganisation());
    body.put("tagline", branding.getTagline());
    body.put("primaryColour", branding.getPrimaryColour());
    body.put("accentColour", branding.getAccentColour());
    body.put("logoUrl", branding.getLogoUrl());
    body.put("supportUrl", branding.getSupportUrl());
    body.put("footerText", branding.getFooterText());
    body.put("credit", branding.getCredit());
    return ResponseEntity.ok().cacheControl(CacheControl.maxAge(Duration.ofMinutes(5))).body(body);
  }
}
