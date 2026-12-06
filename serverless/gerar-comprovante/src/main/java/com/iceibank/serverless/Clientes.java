package com.iceibank.serverless;

import software.amazon.awssdk.http.urlconnection.UrlConnectionHttpClient;
import software.amazon.awssdk.services.dynamodb.DynamoDbClient;
import software.amazon.awssdk.services.s3.S3Client;

import java.net.URI;

/**
 * Clientes da AWS usados pelas funções. No LocalStack, o endpoint vem de AWS_ENDPOINT_URL
 * (injetado pelo LocalStack no ambiente da Lambda); na AWS real a variável não existe e o
 * SDK usa os endpoints oficiais.
 */
final class Clientes {
    private Clientes() { }

    static String endpoint() {
        String url = System.getenv("AWS_ENDPOINT_URL");
        if (url == null || url.isBlank()) {
            String host = System.getenv("LOCALSTACK_HOSTNAME"); // versões antigas do LocalStack
            if (host != null) url = "http://" + host + ":" + System.getenv().getOrDefault("EDGE_PORT", "4566");
        }
        return url == null || url.isBlank() ? null : url;
    }

    static S3Client s3() {
        var b = S3Client.builder().httpClientBuilder(UrlConnectionHttpClient.builder());
        if (endpoint() != null) b.endpointOverride(URI.create(endpoint())).forcePathStyle(true); // S3 local exige path-style
        return b.build();
    }

    static DynamoDbClient dynamo() {
        var b = DynamoDbClient.builder().httpClientBuilder(UrlConnectionHttpClient.builder());
        if (endpoint() != null) b.endpointOverride(URI.create(endpoint()));
        return b.build();
    }
}
