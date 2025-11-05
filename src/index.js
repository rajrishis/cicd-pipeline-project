const express = require('express');
const healthRoutes = require('./health');
const apiRoutes = require('./routes/api');

const app = express();
const PORT = process.env.PORT || 3000;

app.use(express.json());

// Routes
app.use('/health', healthRoutes);
app.use('/api', apiRoutes);

app.get('/', (req, res) => {
  res.json({
    message: 'CI/CD Pipeline Demo Application',
    version: '1.0.0',
    environment: process.env.NODE_ENV || 'development'
  });
});

const server = app.listen(PORT, () => {
  console.log(`Server running on port ${PORT}`);
  console.log(`Environment: ${process.env.NODE_ENV || 'development'}`);
});

module.exports = { app, server };