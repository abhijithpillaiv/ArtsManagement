const mongoClient=require('mongodb').MongoClient

const state={
    db:null
}

module.exports.connect=function(done){
    const url = process.env.MONGODB_URL || "mongodb://localhost:27017"

    const dbname = process.env.MONGODB_DB || 'VcsArts'

    mongoClient.connect(url, {  useNewUrlParser: true, useUnifiedTopology: true }, (err, data)=>{
      if (err) return done(err);
      state.db=data.db(dbname)
    //   db.close();
     done()
    });  
}
module.exports.get=function(){
    return state.db 
}