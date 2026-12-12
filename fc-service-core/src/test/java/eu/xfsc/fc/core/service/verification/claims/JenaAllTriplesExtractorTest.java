package eu.xfsc.fc.core.service.verification.claims;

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

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.fasterxml.jackson.databind.ObjectMapper;
import eu.xfsc.fc.core.pojo.ContentAccessorDirect;
import eu.xfsc.fc.core.pojo.RdfClaim;

import java.util.List;

import org.apache.jena.rdf.model.Model;
import org.apache.jena.rdf.model.ModelFactory;
import org.apache.jena.rdf.model.Property;
import org.apache.jena.rdf.model.RDFNode;
import org.apache.jena.rdf.model.Resource;
import org.apache.jena.rdf.model.Statement;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/**
 * Unit tests for {@link JenaAllTriplesExtractor}.
 */
class JenaAllTriplesExtractorTest {

  private JenaAllTriplesExtractor extractor;
  private ObjectMapper objectMapper;

  @BeforeEach
  void setUp() {
    objectMapper = new ObjectMapper();
    extractor = new JenaAllTriplesExtractor(objectMapper);
  }

  // --- nodeToString: output must match RdfNodeMapper.rdf2String ---

  @Test
  void nodeToString_iriNode_matchesRdfClaimFormat() {
    Model model = ModelFactory.createDefaultModel();
    Resource s = model.createResource("http://example.org/s");
    Property p = model.createProperty("http://example.org/p");
    Resource o = model.createResource("http://example.org/o");
    Statement stmt = model.createStatement(s, p, o);
    RdfClaim claim = new RdfClaim(stmt, objectMapper);

    assertEquals(claim.getSubjectString(), extractor.nodeToString(stmt.getSubject()));
    assertEquals(claim.getPredicateString(), extractor.nodeToString(stmt.getPredicate()));
    assertEquals(claim.getObjectString(), extractor.nodeToString(stmt.getObject()));
  }

  @Test
  void nodeToString_literalNode_matchesRdfClaimFormat() {
    Model model = ModelFactory.createDefaultModel();
    Resource s = model.createResource("http://example.org/s");
    Property p = model.createProperty("http://example.org/p");
    RDFNode literal = model.createLiteral("hello world");
    Statement stmt = model.createStatement(s, p, literal);
    RdfClaim claim = new RdfClaim(stmt, objectMapper);

    assertEquals(claim.getObjectString(), extractor.nodeToString(stmt.getObject()));
    assertEquals("\"hello world\"", extractor.nodeToString(stmt.getObject()));
  }

  @Test
  void nodeToString_blankNode_matchesRdfClaimFormat() {
    Model model = ModelFactory.createDefaultModel();
    Resource s = model.createResource("http://example.org/s");
    Property p = model.createProperty("http://example.org/p");
    Resource blank = model.createResource();
    Statement stmt = model.createStatement(s, p, blank);
    RdfClaim claim = new RdfClaim(stmt, objectMapper);

    String result = extractor.nodeToString(stmt.getObject());
    assertEquals(claim.getObjectString(), result);
    assertFalse(result.startsWith("<"), "Blank node must not be formatted as IRI");
    assertFalse(result.startsWith("\""), "Blank node must not be formatted as literal");
  }

  // --- extractClaims: parse formats ---

  @Test
  void extractClaims_inlineJsonLd_returnsTriples() {
    String jsonLd = """
        {
          "@context": {"ex": "http://example.org/"},
          "@id": "http://example.org/item1",
          "ex:name": "Test"
        }
        """;

    List<RdfClaim> claims = extractor.extractClaims(new ContentAccessorDirect(jsonLd));

    assertNotNull(claims);
    assertFalse(claims.isEmpty());
    assertEquals(1, claims.size());
    assertEquals("<http://example.org/item1>", claims.getFirst().getSubjectString());
  }

  @Test
  void extractClaims_namedGraphContent_isIndexed() {
    // Same shape as a VC 1.1 presentation: the embedded credential lives in a named graph
    // ("@container": "@graph"). Those claims used to be dropped, leaving only the envelope.
    String jsonLd = """
        {
          "@context": {
            "ex": "http://example.org/",
            "credential": {"@id": "ex:credential", "@container": "@graph"}
          },
          "@id": "http://example.org/presentation1",
          "credential": {
            "@id": "http://example.org/participant1",
            "ex:address": {"ex:locality": "Nkozi"}
          }
        }
        """;

    List<RdfClaim> claims = extractor.extractClaims(new ContentAccessorDirect(jsonLd));

    assertTrue(claims.stream().anyMatch(c -> c.getObjectString().equals("\"Nkozi\"")),
        "nested claim inside the named graph must be extracted: " + claims);
    assertTrue(claims.stream().anyMatch(c -> c.getSubjectString().equals("<http://example.org/participant1>")
        && c.getPredicateString().equals("<http://example.org/address>")),
        "named-graph subject must be extracted: " + claims);
    assertTrue(claims.stream().anyMatch(c -> c.getSubjectString().equals("<http://example.org/presentation1>")),
        "default-graph envelope must still be extracted: " + claims);
  }

  @Test
  void extractClaims_turtle_returnsTriples() {
    String turtle = """
        @prefix ex: <http://example.org/> .
        <http://example.org/item1> ex:name "Test" .
        """;

    List<RdfClaim> claims = extractor.extractClaims(
        new ContentAccessorDirect(turtle, "text/turtle"));

    assertNotNull(claims);
    assertEquals(1, claims.size());
    assertEquals("<http://example.org/item1>", claims.getFirst().getSubjectString());
  }
}
