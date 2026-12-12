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

import java.util.Objects;

import eu.xfsc.fc.core.util.RdfNodeMapper;
import lombok.Getter;
import org.apache.jena.rdf.model.RDFNode;
import org.apache.jena.rdf.model.Statement;
import com.fasterxml.jackson.databind.ObjectMapper;

/**
 * POJO Class for holding a Claim. A Claim is a triple represented by a subject, predicate, and object.
 */
public class RdfClaim {

  @Getter
  private Statement triple;
  private final String subject;
  private final String predicate;
  private final String object;

  public RdfClaim(Statement triple, ObjectMapper objectMapper) {
    this.triple = triple;
    this.subject = RdfNodeMapper.rdf2String(triple.getSubject(), objectMapper);
    this.predicate = RdfNodeMapper.rdf2String(triple.getPredicate(), objectMapper);
    this.object = RdfNodeMapper.rdf2String(triple.getObject(), objectMapper);
  }

  public RdfClaim(String subject, String predicate, String object) {
    this.subject = subject;
    this.predicate = predicate;
    this.object = object;
  }

    public RDFNode getSubject() {
    return triple == null ? null : triple.getSubject();
  }

  public String getSubjectString() {
    return subject;
  }

  public String getSubjectValue() {
      return triple == null ? extractValue(subject) : nodeValue(triple.getSubject());
  }

  public RDFNode getPredicate() {
    return triple == null ? null : triple.getPredicate();
  }

  public String getPredicateString() {
    return predicate;
  }

  public String getPredicateValue() {
      return triple == null ? extractValue(predicate) : nodeValue(triple.getPredicate());
  }

  public RDFNode getObject() {
    return triple == null ? null : triple.getObject();
  }

  public String getObjectString() {
    return object;
  }

  public String getObjectValue() {
      return triple == null ? extractValue(object) : nodeValue(triple.getObject());
  }

  /**
   * Renders the claim as one N-Triples/Turtle statement, as parsed by
   * {@link eu.xfsc.fc.core.util.ClaimValidator}.
   *
   * <p>The internal claim format stores blank nodes as their raw label (see
   * {@link eu.xfsc.fc.core.util.RdfNodeMapper#rdf2String}), which is not valid Turtle: written out
   * as-is, a blank node made any credential with nested objects fail to parse (HTTP 500). Here
   * blank nodes get the {@code _:} prefix, and their labels are escaped to the Turtle
   * BLANK_NODE_LABEL grammar. Equal labels still map to the same node, so the nested structure
   * survives the round trip.</p>
   */
  public String asTriple() {
    return String.format("%s %s %s . \n",
        turtleTerm(getSubject(), subject), turtleTerm(getPredicate(), predicate), turtleTerm(getObject(), object));
  }

  private static String turtleTerm(RDFNode node, String encoded) {
    boolean blank = node != null ? node.isAnon() : isRawBlankLabel(encoded);
    if (blank) {
      return "_:" + toBlankNodeLabel(encoded.strip());
    }
    return encoded;
  }

  /**
   * In the string-only internal format (claims built without a Jena node, e.g. by
   * {@code JenaAllTriplesExtractor}) an IRI starts with {@code <}, a literal with {@code "}, and
   * anything else is a raw blank-node label. A term that already carries {@code _:} is left as is.
   * Surrounding whitespace is ignored, as Turtle ignores it.
   */
  private static boolean isRawBlankLabel(String encoded) {
    if (encoded == null) {
      return false;
    }
    String term = encoded.strip();
    return !term.isEmpty() && !term.startsWith("<") && !term.startsWith("\"") && !term.startsWith("_:");
  }

  /**
   * Escapes a raw blank-node label into characters valid in a Turtle BLANK_NODE_LABEL. Letters,
   * digits and '_' pass through; any other character becomes {@code -<hex code point>-}. Two
   * distinct labels never escape to the same string.
   */
  static String toBlankNodeLabel(String raw) {
    // Constant 'b' prefix: a label may not start with '-', and a fixed prefix keeps the mapping
    // injective (a conditional prefix would let "-x" and "b-x" collide).
    StringBuilder sb = new StringBuilder(raw.length() + 1).append('b');
    raw.codePoints().forEach(cp -> {
      if ((cp >= 'a' && cp <= 'z') || (cp >= 'A' && cp <= 'Z') || (cp >= '0' && cp <= '9') || cp == '_') {
        sb.appendCodePoint(cp);
      } else {
        sb.append('-').append(Integer.toHexString(cp)).append('-');
      }
    });
    return sb.toString();
  }

  @Override
  public int hashCode() {
    return Objects.hash(object, predicate, subject);
  }

  @Override
  public boolean equals(Object obj) {
      if (this == obj)
          return true;
      if (!(obj instanceof RdfClaim other))
          return false;
      return Objects.equals(object, other.object)
              && Objects.equals(predicate, other.predicate)
              && Objects.equals(subject, other.subject);
  }

    @Override
  public String toString() {
    return "Claim[" + subject + " " + predicate + " " + object + "]";
  }

    private static String extractValue(String encoded) {
        if (isIri(encoded)) {
            return encoded.substring(1, encoded.length() - 1);
        }
        if (isLiteral(encoded)) {
            return encoded.substring(1, encoded.length() - 1);
        }
        // is blank node: raw label string, return as is
        return encoded;
    }

    private static boolean isLiteral(String encoded) {
        return encoded.startsWith("\"") && encoded.endsWith("\"");
    }

    private static boolean isIri(String encoded) {
        return encoded.startsWith("<") && encoded.endsWith(">");
    }

    private String nodeValue(RDFNode node) {
    if (node.isAnon()) {
      return node.asResource().getId().getLabelString();
    }
    if (node.isLiteral()) {
      return node.asLiteral().getLexicalForm();
    }
    return node.asResource().getURI();
  }

}
