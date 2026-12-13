package eu.xfsc.fc.core.config;

/*-
 * ---license-start
 * fc-service-core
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

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;

import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

import io.nats.client.JetStreamApiException;
import io.nats.client.JetStreamManagement;
import io.nats.client.api.StreamConfiguration;
import io.nats.client.api.StreamInfo;

/**
 * The publisher creates its stream when none exists, so asset notifications do not fail with
 * "503 No Responders" when no subscriber has created it (defect D-3), and it never deletes or
 * replaces an existing stream.
 */
class NatsConfigTest {

  private final JetStreamManagement jsm = mock(JetStreamManagement.class);

  @Test
  void ensureStream_missing_createsItForTheSubject() throws Exception {
    JetStreamApiException error404 = apiError(404);
    when(jsm.getStreamInfo("fc-asset")).thenThrow(error404);
    StreamInfo created = mock(StreamInfo.class);
    when(created.getConfiguration()).thenReturn(StreamConfiguration.builder().name("fc-asset").build());
    when(jsm.addStream(any())).thenReturn(created);

    NatsConfig.ensureStream(jsm, "fc-asset", "fc.asset.*");

    ArgumentCaptor<StreamConfiguration> config = ArgumentCaptor.forClass(StreamConfiguration.class);
    verify(jsm).addStream(config.capture());
    assertEquals("fc-asset", config.getValue().getName());
    assertEquals("fc.asset.*", config.getValue().getSubjects().getFirst());
  }

  @Test
  void ensureStream_existing_isKeptUntouched() throws Exception {
    when(jsm.getStreamInfo("fc-asset")).thenReturn(mock(StreamInfo.class));

    NatsConfig.ensureStream(jsm, "fc-asset", "fc.asset.*");

    verify(jsm, never()).addStream(any());
    verify(jsm, never()).deleteStream(any());
  }

  @Test
  void ensureStream_creationFails_doesNotStopTheService() throws Exception {
    JetStreamApiException error404 = apiError(404);
    when(jsm.getStreamInfo("fc-asset")).thenThrow(error404);
    JetStreamApiException error400 = apiError(400);
    when(jsm.addStream(any())).thenThrow(error400);

    assertDoesNotThrow(() -> NatsConfig.ensureStream(jsm, "fc-asset", "fc.asset.*"));
  }

  @Test
  void ensureStream_checkFailsForAnotherReason_doesNotCreate() throws Exception {
    JetStreamApiException error503 = apiError(503);
    when(jsm.getStreamInfo("fc-asset")).thenThrow(error503);

    assertDoesNotThrow(() -> NatsConfig.ensureStream(jsm, "fc-asset", "fc.asset.*"));
    verify(jsm, never()).addStream(any());
  }

  private static JetStreamApiException apiError(int code) {
    JetStreamApiException ex = mock(JetStreamApiException.class);
    when(ex.getErrorCode()).thenReturn(code);
    return ex;
  }
}
