package eu.xfsc.fc.core.util;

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

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.io.StringReader;
import java.util.List;

import org.apache.jena.rdf.model.Model;
import org.apache.jena.rdf.model.ModelFactory;
import org.apache.jena.rdf.model.Resource;
import org.apache.jena.riot.Lang;
import org.apache.jena.riot.RDFDataMgr;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import com.fasterxml.jackson.databind.ObjectMapper;

import eu.xfsc.fc.core.exception.QueryException;
import eu.xfsc.fc.core.pojo.RdfClaim;

/**
 * Regression tests for literal and blank-node handling in {@link ClaimValidator#validateClaims(List)}.
 *
 * <p>Jena 6 stopped honouring {@code JenaParameters.enableEagerLiteralValidation} on the RIOT
 * parsing path: an ill-formed typed literal is only reported as a parser warning, and the
 * {@code DatatypeFormatException} surfaces later, when the value is read. {@code ClaimValidator}
 * compensates with an explicit post-parse check. These tests pin that behaviour so a future Jena
 * major cannot drop it silently — the rejection assertion is keyed to the message the explicit
 * check produces, not to any message RIOT emits on its own.
 */
class ClaimValidatorTest {

    private static final String XSD_INT = "<http://www.w3.org/2001/XMLSchema#int>";
    private static final String SUBJECT = "<http://example.org/claims/subject>";
    private static final String PREDICATE = "<http://example.org/claims/count>";

    /** Fragment of the message emitted by the explicit ill-formed-literal check. */
    private static final String ILL_FORMED_LITERAL_MSG = "is not valid for datatype";

    private final ClaimValidator claimValidator = new ClaimValidator();

    @Test
    @DisplayName("A typed literal with an ill-formed lexical form is rejected as a QueryException")
    void rejectsIllFormedTypedLiteral() {
        List<RdfClaim> claims = List.of(
                new RdfClaim(SUBJECT, PREDICATE, "\"Fourty two\"^^" + XSD_INT));

        QueryException ex = assertThrows(QueryException.class, () -> claimValidator.validateClaims(claims));

        assertTrue(ex.getMessage().contains(ILL_FORMED_LITERAL_MSG),
                "Expected the ill-formed-literal check to report the offending lexical form, but got: "
                        + ex.getMessage());
        assertTrue(ex.getMessage().contains("Fourty two"),
                "Expected the offending lexical form in the message, but got: " + ex.getMessage());
    }

    @Test
    @DisplayName("A typed literal with a well-formed lexical form is accepted")
    void acceptsWellFormedTypedLiteral() {
        List<RdfClaim> claims = List.of(
                new RdfClaim(SUBJECT, PREDICATE, "\"42\"^^" + XSD_INT));

        assertDoesNotThrow(() -> claimValidator.validateClaims(claims));
    }

    @Test
    @DisplayName("Claims with blank nodes (nested JSON-LD objects) validate and stay linked")
    void acceptsBlankNodesAndKeepsThemLinked() {
        // Regression: blank nodes were written without the "_:" prefix, so any credential
        // with a nested object (e.g. gx:legalAddress) failed to parse and returned HTTP 500.
        Model source = ModelFactory.createDefaultModel();
        RDFDataMgr.read(source, new StringReader("""
                <http://example.org/participant> <http://example.org/legalAddress> [
                    <http://example.org/country> "DE" ;
                    <http://example.org/locality> "Berlin"
                ] .
                """), null, Lang.TTL);
        ObjectMapper mapper = new ObjectMapper();
        // Built from strings exactly as JenaAllTriplesExtractor does in production (no Jena node kept).
        List<RdfClaim> claims = source.listStatements().toList().stream()
                .map(st -> new RdfClaim(RdfNodeMapper.rdf2String(st.getSubject(), mapper),
                        RdfNodeMapper.rdf2String(st.getPredicate(), mapper),
                        RdfNodeMapper.rdf2String(st.getObject(), mapper)))
                .toList();

        Model result = assertDoesNotThrow(() -> claimValidator.validateClaims(claims));

        assertEquals(3, result.size());
        Resource address = result.listObjectsOfProperty(result.createProperty("http://example.org/legalAddress"))
                .next().asResource();
        assertTrue(address.isAnon(), "nested object should stay a blank node");
        assertEquals(2, address.listProperties().toList().size(),
                "both nested properties should hang off the same blank node");
    }
}
