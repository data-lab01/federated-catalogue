package eu.xfsc.fc.core.pojo;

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
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import org.apache.jena.rdf.model.Model;
import org.apache.jena.rdf.model.ModelFactory;
import org.apache.jena.rdf.model.Resource;
import org.apache.jena.rdf.model.Statement;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import com.fasterxml.jackson.databind.ObjectMapper;

class RdfClaimTest {

  @Test
  @DisplayName("asTriple() prefixes blank nodes with _: and leaves IRIs and literals alone")
  void asTripleRendersBlankNodesAsTurtle() {
    Model m = ModelFactory.createDefaultModel();
    Resource bnode = m.createResource();
    Statement st = m.createStatement(m.createResource("http://example.org/s"),
        m.createProperty("http://example.org/p"), bnode);

    String triple = new RdfClaim(st, new ObjectMapper()).asTriple();

    assertTrue(triple.startsWith("<http://example.org/s> <http://example.org/p> _:b"), triple);
  }

  @Test
  @DisplayName("String-built claims (as JenaAllTriplesExtractor makes them) get _: on raw blank labels")
  void asTripleRendersRawBlankLabelsFromStringClaims() {
    RdfClaim claim = new RdfClaim("<http://example.org/s>", "<http://example.org/p>", "027138130b19fd49");
    assertEquals("<http://example.org/s> <http://example.org/p> _:b027138130b19fd49 . \n", claim.asTriple());

    RdfClaim typed = new RdfClaim("<http://example.org/s>", "<http://example.org/p>",
        "\"42\"^^<http://www.w3.org/2001/XMLSchema#int>");
    assertTrue(typed.asTriple().contains(" \"42\"^^<"), "typed literal must stay a literal");

    RdfClaim padded = new RdfClaim("<http://example.org/s>", "<http://example.org/p>", " \"Portal3\"");
    assertTrue(padded.asTriple().contains(" \"Portal3\""), "a whitespace-padded literal must stay a literal");

    RdfClaim prefixed = new RdfClaim("_:x", "<http://example.org/p>", "<http://example.org/o>");
    assertTrue(prefixed.asTriple().startsWith("_:x "), "an existing _: label must not be prefixed twice");
  }

  @Test
  @DisplayName("String-built claims are rendered unchanged")
  void asTripleKeepsStringClaimsUnchanged() {
    RdfClaim claim = new RdfClaim("<http://example.org/s>", "<http://example.org/p>", "\"42\"");
    assertEquals("<http://example.org/s> <http://example.org/p> \"42\" . \n", claim.asTriple());
  }

  @Test
  @DisplayName("Blank-node labels are escaped to valid, collision-free Turtle labels")
  void blankNodeLabelEscaping() {
    assertEquals("bc988abc", RdfClaim.toBlankNodeLabel("c988abc"));
    assertEquals("bb0", RdfClaim.toBlankNodeLabel("b0"));
    assertEquals("ba-3a-b", RdfClaim.toBlankNodeLabel("a:b"));
    assertTrue(RdfClaim.toBlankNodeLabel("-x").matches("[A-Za-z0-9_][A-Za-z0-9_-]*"));
    assertNotEquals(RdfClaim.toBlankNodeLabel("-x"), RdfClaim.toBlankNodeLabel("b-x"));
    assertNotEquals(RdfClaim.toBlankNodeLabel("a:b"), RdfClaim.toBlankNodeLabel("a.b"));
  }
}
