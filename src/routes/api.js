const express = require('express');
const router = express.Router();

router.get('/users', (req, res) => {
  res.json({
    users: [
      { id: 1, name: 'John Doe' },
      { id: 2, name: 'Jane Smith' }
    ]
  });
});

router.post('/users', (req, res) => {
  const { name } = req.body;
  res.status(201).json({
    message: 'User created',
    user: { id: 3, name }
  });
});

module.exports = router;
module.exports = router;