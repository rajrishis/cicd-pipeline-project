const request = require('supertest');
const express = require('express');

describe('Integration Tests', () => {
  let app;
  let server;

  beforeAll((done) => {
    app = require('../../src/index');
    server = app.listen(0, () => {
      done();
    });
  });

  afterAll((done) => {
    server.close(done);
  });

  describe('Health Check', () => {
    it('should return 200 for health check', async () => {
      const response = await request(server)
        .get('/health')
        .expect(200);

      expect(response.body).toHaveProperty('status', 'healthy');
      expect(response.body).toHaveProperty('timestamp');
      expect(response.body).toHaveProperty('uptime');
    });
  });

  describe('API Endpoints', () => {
    it('should return 200 for API status', async () => {
      const response = await request(server)
        .get('/api/v1/status')
        .expect(200);

      expect(response.body).toHaveProperty('message');
    });

    it('should handle POST requests to API', async () => {
      const testData = {
        name: 'integration-test',
        value: 42
      };

      const response = await request(server)
        .post('/api/v1/data')
        .send(testData)
        .expect(201);

      expect(response.body).toHaveProperty('success', true);
    });

    it('should handle GET requests to API', async () => {
      const response = await request(server)
        .get('/api/v1/data')
        .expect(200);

      expect(Array.isArray(response.body.data)).toBe(true);
    });
  });

  describe('Error Handling', () => {
    it('should return 404 for non-existent routes', async () => {
      await request(server)
        .get('/non-existent-route')
        .expect(404);
    });

    it('should handle malformed JSON', async () => {
      await request(server)
        .post('/api/v1/data')
        .send('malformed json')
        .set('Content-Type', 'application/json')
        .expect(400);
    });
  });
});