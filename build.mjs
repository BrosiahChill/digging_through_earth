import { build } from 'esbuild';
import { readFileSync,writeFileSync } from 'node:fs';

const {outputFiles:[bundle]}=await build({
  entryPoints:['src/game.js'],bundle:true,format:'iife',target:'es2022',write:false,
  minify:true,legalComments:'inline',loader:{'.gz':'binary','.mp3':'binary'}
});
const css=readFileSync('src/style.css','utf8');
const html=readFileSync('src/page.html','utf8')
  .replace('</head>',()=>'<script type="text/plain" id="third-party-notices">'+readFileSync('THIRD-PARTY.txt','utf8')+'</script></head>')
  .replace('/*game-styles*/',()=>css)
  .replace('/*game-script*/',()=>bundle.text.replace(/<\/script/gi,'<\\/script'));
writeFileSync('Play.html',html);
console.log('Offline build ready · Play.html · '+(Buffer.byteLength(html)/1e6).toFixed(1)+' MB');
