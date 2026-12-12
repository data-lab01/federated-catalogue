package eu.xfsc.fc.demo.config;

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

import java.util.regex.Pattern;

import org.springframework.boot.context.properties.ConfigurationProperties;

import jakarta.annotation.PostConstruct;
import lombok.Getter;
import lombok.Setter;

/**
 * Deploy-time branding of the portal ({@code portal.branding.*}).
 *
 * <p>Defaults are neutral, so an unconfigured portal looks like the stock Federated Catalogue.
 * An operator brands it for an organisation through properties or environment variables
 * (e.g. {@code PORTAL_BRANDING_NAME}), or a profile such as {@code umu}.</p>
 *
 * <p>Values reach the browser, so they are validated at startup: colours must be hex, URLs must
 * be http(s) or site-relative (a leading {@code //} is refused, as browsers treat it as an
 * external address). The page inserts text values as text, never as HTML.</p>
 */
@Getter
@Setter
@ConfigurationProperties(prefix = "portal.branding")
public class BrandingProperties {

  private static final Pattern HEX_COLOUR = Pattern.compile("^#[0-9a-fA-F]{6}$");
  private static final Pattern SAFE_URL = Pattern.compile("^(https?://[^\\s\"'<>]+|/(?!/)[^\\s\"'<>]*)$");

  /** Product name in the header, tab title and welcome card. */
  private String name = "Federated Catalogue";
  /** Organisation operating this portal; empty for none. */
  private String organisation = "";
  /** One-line subtitle under the welcome heading. */
  private String tagline = "Please log in to access the Federated Catalogue.";
  /** Header and primary-button colour. */
  private String primaryColour = "#000094";
  /** Accent colour (header underline, active menu marker, links). */
  private String accentColour = "#000094";
  /** Optional logo shown in the header and on the welcome card; empty for an icon. */
  private String logoUrl = "";
  /** Optional help link shown in the footer. */
  private String supportUrl = "";
  /** Optional footer text, e.g. the operating unit. */
  private String footerText = "";
  /** Optional credit line in the footer, e.g. who built this deployment. */
  private String credit = "";

  @PostConstruct
  public void validate() {
    requireMatch("primary-colour", primaryColour, HEX_COLOUR);
    requireMatch("accent-colour", accentColour, HEX_COLOUR);
    if (!logoUrl.isBlank()) {
      requireMatch("logo-url", logoUrl, SAFE_URL);
    }
    if (!supportUrl.isBlank()) {
      requireMatch("support-url", supportUrl, SAFE_URL);
    }
  }

  private static void requireMatch(String key, String value, Pattern pattern) {
    if (value == null || !pattern.matcher(value).matches()) {
      throw new IllegalArgumentException("portal.branding." + key + " is invalid: " + value);
    }
  }
}
