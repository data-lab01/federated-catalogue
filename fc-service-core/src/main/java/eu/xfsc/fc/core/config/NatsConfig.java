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

import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import io.nats.client.Connection;
import io.nats.client.ErrorListener;
import io.nats.client.JetStreamApiException;
import io.nats.client.JetStreamManagement;
import io.nats.client.Nats;
import io.nats.client.Options;
import io.nats.client.api.RetentionPolicy;
import io.nats.client.api.StorageType;
import io.nats.client.api.StreamConfiguration;
import io.nats.client.api.StreamInfo;
import lombok.extern.slf4j.Slf4j;

@Slf4j
@Configuration
public class NatsConfig {

    @Value("${publisher.url}")
    private String pubUrl;
    @Value("${subscriber.url}")
    private String subUrl;
    @Value("${publisher.subject:fc.asset}")
    private String pubSubject;
    @Value("${publisher.stream:fc-asset}")
    private String pubStream;
    //@Value("${pub-sub.user}")
    //private String user;
    //@Value("${pub-sub.password}")
    //private String password;
    
	@Bean("pubConnection")
	@ConditionalOnProperty(value = "publisher.impl", havingValue = "nats") 
	public Connection pubConnection() throws Exception {
		Connection nats = Nats.connect(
	        new Options.Builder()
                .server(pubUrl)
                .connectionListener((connection, eventType) -> {
                	log.debug("onConnectionEvent; event: {}", eventType);
                })
                .errorListener(new ErrorListener(){})
                .build());
		log.info("pubConnection; connecton established at {}; {}", pubUrl, nats);
		// JetStream publishes need a stream for the subject. Without one (e.g. no subscriber has
		// run yet) every publish fails with "503 No Responders".
		ensureStream(nats.jetStreamManagement(), pubStream, pubSubject + ".*");
		return nats;
	}

	@Bean("subConnection")
	@ConditionalOnProperty(value = "subscriber.impl", havingValue = "nats") 
	public Connection subConnection() throws Exception {
		Connection nats = Nats.connect(
	        new Options.Builder()
                .server(subUrl)
                .connectionListener((connection, eventType) -> {})
                .errorListener(new ErrorListener(){})
                .build());
		log.info("subConnection; connecton established at {}; {}", subUrl, nats);
		return nats;
	}
	
    /**
     * Creates the stream if it does not exist yet. Unlike {@link #createOrReplaceStream}, an existing
     * stream (and its messages) is kept, and a failure is logged without stopping the service:
     * notifications are best-effort, publishing the asset itself must still work.
     */
    public static void ensureStream(JetStreamManagement jsm, String stream, String subject) {
        try {
            jsm.getStreamInfo(stream);
            log.info("stream; using existing: {}", stream);
            return;
        } catch (JetStreamApiException ex) {
            if (ex.getErrorCode() != 404) {
                log.warn("stream; cannot check {}: {}", stream, ex.getMessage());
                return;
            }
        } catch (Exception ex) {
            log.warn("stream; cannot check {}: {}", stream, ex.getMessage());
            return;
        }
        try {
            StreamInfo si = jsm.addStream(StreamConfiguration.builder().name(stream).subjects(subject).build());
            log.info("stream; created: {} for {}", si.getConfiguration().getName(), subject);
        } catch (Exception ex) {
            log.warn("stream; could not create {} for {}: {}", stream, subject, ex.getMessage());
        }
    }

    public static void createOrReplaceStream(JetStreamManagement jsm, String stream, String subject) {
        // in case the stream was here before, we want a completely new one
        try { jsm.deleteStream(stream); } catch (Exception ignore) {}

        try {
        	StreamConfiguration sc = StreamConfiguration.builder()
        	    .name(stream)
        	    .subjects(subject)
        	    //.retentionPolicy(RetentionPolicy.WorkQueue)
        	    .build();
            StreamInfo si = jsm.addStream(sc);
            log.info("stream; created: {}", si.getConfiguration().getName());
        } catch (Exception ex) {
        	log.error("error creating stream", ex);
            System.exit(-1);
        }
    }	
}
