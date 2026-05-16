import request from 'supertest';
import mongoose from 'mongoose';
import app from '../app';
import User from '../models/User';

// Vérification de la variable d'environnement
if (!process.env.MONGO_URI) {
  console.error("ERROR: MONGO_URI is not defined. Please check your .env file.");
  process.exit(1);
}

beforeAll(async () => {
  await mongoose.connect(process.env.MONGO_URI);
});

beforeEach(async () => {
  await User.deleteMany({});
});

afterAll(async () => {
  await mongoose.connection.close();
  await mongoose.disconnect();
});

describe('AUTHENTIFICATION - AgriAdvisor', () => {

  test('Inscription utilisateur', async () => {
    const res = await request(app)
      .post('/api/auth/register')
      .send({
        nom: 'Ndao',
        prenom: 'Babacar',
        email: 'babacar@test.com',
        motDePasse: '123456'
      });

    expect(res.statusCode).toBe(201);
    expect(res.body).toHaveProperty('token');
  });

  test('Connexion utilisateur', async () => {
    // Inscription préalable
    const registerRes = await request(app)
      .post('/api/auth/register')
      .send({
        nom: 'Ndao',
        prenom: 'Babacar',
        email: 'babacar@test.com',
        motDePasse: '123456'
      });

    expect(registerRes.statusCode).toBe(201);

    // Tentative de connexion
    const res = await request(app)
      .post('/api/auth/login')
      .send({
        email: 'babacar@test.com',
        motDePasse: '123456'
      });

    expect(res.statusCode).toBe(200);
    expect(res.body).toHaveProperty('token');
  });

  test('Échec connexion (mauvais mot de passe)', async () => {
    const res = await request(app)
      .post('/api/auth/login')
      .send({
        email: 'babacar@test.com',
        motDePasse: 'wrongpass'
      });

    expect(res.statusCode).toBe(401);
  });

  test('Échec connexion (utilisateur inexistant)', async () => {
    const res = await request(app)
      .post('/api/auth/login')
      .send({
        email: 'fake@test.com',
        motDePasse: 'wrongpass'
      });

    expect(res.statusCode).toBe(401);
  });

});