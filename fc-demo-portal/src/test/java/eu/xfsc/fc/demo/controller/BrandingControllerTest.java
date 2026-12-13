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

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.security.oauth2.client.registration.ClientRegistrationRepository;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import eu.xfsc.fc.demo.config.BrandingProperties;
import eu.xfsc.fc.demo.config.SecurityConfig;

/**
 * Branding endpoint: public (the login page needs it before sign-in), neutral by default, and
 * driven by the {@code umu} profile when active. Invalid values must stop the portal at startup
 * instead of reaching the browser.
 */
class BrandingControllerTest {

  @WebMvcTest(BrandingController.class)
  @Import(SecurityConfig.class)
  @Nested
  class Defaults {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private ClientRegistrationRepository clientRegistrationRepository;

    @Test
    void branding_isPublic_andNeutralByDefault() throws Exception {
      mockMvc.perform(get("/branding"))
          .andExpect(status().isOk())
          .andExpect(jsonPath("$.name").value("Federated Catalogue"))
          .andExpect(jsonPath("$.organisation").value(""))
          .andExpect(jsonPath("$.primaryColour").value("#000094"))
          .andExpect(jsonPath("$.logoUrl").value(""))
          .andExpect(jsonPath("$.credit").value(""));
    }
  }

  @WebMvcTest(BrandingController.class)
  @Import(SecurityConfig.class)
  @ActiveProfiles("umu")
  @Nested
  class UmuProfile {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private ClientRegistrationRepository clientRegistrationRepository;

    @Test
    void branding_usesUmuValues() throws Exception {
      mockMvc.perform(get("/branding"))
          .andExpect(status().isOk())
          .andExpect(jsonPath("$.name").value("UMU Federated Catalogue"))
          .andExpect(jsonPath("$.organisation").value("Uganda Martyrs University"))
          .andExpect(jsonPath("$.primaryColour").value("#12355B"))
          .andExpect(jsonPath("$.accentColour").value("#C8A13A"))
          .andExpect(jsonPath("$.supportUrl").value("https://umu.ac.ug"))
          .andExpect(jsonPath("$.credit").value("Built by Robert Bakyayita"));
    }
  }

  @Nested
  class Validation {

    @ParameterizedTest
    @ValueSource(strings = {"red", "#12345", "#1234567", "#GGGGGG", "javascript:alert(1)"})
    void invalidColour_isRefused(String colour) {
      BrandingProperties p = new BrandingProperties();
      p.setPrimaryColour(colour);
      assertThrows(IllegalArgumentException.class, p::validate);
    }

    @ParameterizedTest
    @ValueSource(strings = {"javascript:alert(1)", "//evil.example/logo.svg", "data:image/svg+xml,<svg/>",
        "https://x/\"onerror=\"alert(1)", "logo.svg"})
    void unsafeLogoUrl_isRefused(String url) {
      BrandingProperties p = new BrandingProperties();
      p.setLogoUrl(url);
      assertThrows(IllegalArgumentException.class, p::validate);
    }

    @ParameterizedTest
    @ValueSource(strings = {"", "/images/umu-logo.svg", "https://umu.ac.ug/logo.png"})
    void safeLogoUrl_isAccepted(String url) {
      BrandingProperties p = new BrandingProperties();
      p.setLogoUrl(url);
      assertDoesNotThrow(p::validate);
    }
  }
}
