var createError = require('http-errors');
var express = require('express');
var path = require('path');
var cookieParser = require('cookie-parser');
var logger = require('morgan');
var db = require('./config/connection')
var cors = require('cors')

db.connect((err)=>{
  if(err){
    console.log(err);;
  }
  else{
    console.log("db Connected");
  }
})

var loginRouter = require('./routes/login');
var studentRouter = require('./routes/student');
var teacherRouter = require('./routes/teacher');
var app = express();


app.use(cors())
app.use(logger('dev'));
app.use(express.json());
app.use(express.urlencoded({ extended: false }));
app.use(cookieParser());
app.use(express.static(path.join(__dirname, 'public')));

app.use('/api', loginRouter);
app.use('/api/student', studentRouter);
app.use('/api/teacher',teacherRouter);

// Production: serve React build from same origin (/api, /image)
if (process.env.NODE_ENV === 'production') {
  var fs = require('fs');
  var frontendBuild = path.join(__dirname, '../frontend/build');
  if (fs.existsSync(path.join(frontendBuild, 'index.html'))) {
    app.use(express.static(frontendBuild));
    app.get('*', function(req, res, next) {
      if (req.path.indexOf('/api') === 0) return next();
      res.sendFile(path.join(frontendBuild, 'index.html'));
    });
  }
}

// catch 404 and forward to error handler
app.use(function(req, res, next) {
  next(createError(404));
});

// error handler
app.use(function(err, req, res, next) {
  res.status(err.status || 500);
  res.json({
    message: err.message,
    error: req.app.get('env') === 'development' ? err : {}
  });
});

module.exports = app;
