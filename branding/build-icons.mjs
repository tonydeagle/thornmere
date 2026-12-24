import {writeFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
process.chdir(fileURLToPath(new URL('..', import.meta.url)));
const ink='#0B0B0A', paper='#F0EBDD', accent='#D8CFB8';
const line=(d,w=4.6,c=paper)=>`<path d="${d}" stroke="${c}" stroke-width="${w}" fill="none" stroke-linecap="round" stroke-linejoin="round"/>`;
const fill=(d,c=paper)=>`<path d="${d}" fill="${c}" fill-rule="evenodd"/>`;
const dot=(x,y,r,c=paper)=>`<circle cx="${x}" cy="${y}" r="${r}" fill="${c}"/>`;
const star=(x,y,r)=>fill(`M${x} ${y-r}q1 ${r-1} ${r} ${r}q${1-r} 1 -${r} ${r}q-1 ${1-r} -${r} -${r}q${r-1} -1 ${r} -${r}Z`);
const frame='M60 6Q109 19 109 59V99L60 114 11 99V59Q11 19 60 6Z';
function icon(keys,title,art){
 const svg=`<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 120 120">
  <title>Thornmere — ${title}</title>
  <path d="${frame}" fill="${ink}" stroke="${ink}" stroke-width="7"/>
  <path d="${frame}" fill="none" stroke="${paper}" stroke-width="3"/>
  ${fill('M60 13l4 6-4 6-4-6ZM60 96l4 5-4 5-4-5Z',accent)}
  ${line('M29 94L50 100M70 100L91 94',2,accent)}
  ${art}
</svg>\n`;
 for(const key of keys.split(' '))writeFileSync('icons/'+key+'.svg',svg);
}
icon('folio','Folio',line('M27 76V43H50L57 51H89V59',5)+fill('M32 56H97L89 85H24Z')+line('M53 64H70',3.5,ink));
icon('omarchy-browser google-chrome chromium firefox','Compass',line('M60 32a29 29 0 1 0 .01 0M60 32v6M60 90v-6M31 61h6M89 61h-6',3.6)+fill('M81 40L67 68 39 82 53 54ZM60 56L55 61 60 66 65 61Z'));
icon('omarchy-terminal foot kitty Alacritty com.mitchellh.ghostty','Terminal',line('M33 45L54 61 33 77M60 78H86',7)+star(78,43,9));
icon('omarchy-agent','Oracle',line('M24 62Q60 20 96 62Q60 104 24 62Z',4.5)+dot(60,62,16)+star(60,62,10).replace(paper,ink)+line('M60 29V36M38 36L42 42M82 36L78 42',3.5));
icon('omacalc','Reckoner',line('M60 36V85M33 60H87',2.5,accent)+line('M33 45H49M41 37V53M71 45H87M35 70L47 82M47 70L35 82M71 72H87M71 80H87',4.5));
icon('omawrite','Quill',fill('M32 85C47 68 33 48 60 39L52 51 68 35 91 30 86 54 70 62 83 61Q75 76 45 74ZM39 75L80 41 46 75Z')+line('M30 87L66 55',3.5)+line('M51 85H86',4));
icon('cliamp','Minstrel',fill('M43 41L86 31V72H80V46L49 53V79H43Z')+dot(38,78,11)+dot(75,71,11));
icon('omarchy-game-vibes','Games',fill('M39 42C23 42 23 77 25 83Q30 93 47 75H73Q90 93 95 83C97 77 97 42 81 42Z')+line('M35 59H52M43.5 50.5V67.5',5,ink)+dot(73,63,4,ink)+dot(83,54,4,ink)+line('M60 41V33',4));
icon('omaview','Landscape',line('M27 45V82H93V45Z',4)+fill('M29 80L51 55 63 69 74 59 92 80Z')+dot(73,52,5));
icon('text-editor plain nvim','Manuscript',line('M36 34H71L84 47V87H36ZM69 36V49H83M47 61H73M47 73H67',4.5));
icon('org.gnome.Papers','Book',line('M60 48Q42 36 28 41V78Q44 73 60 85Q76 73 92 78V41Q78 36 60 48V85',4.5)+fill('M71 43V62L76 57 81 61V40Z'));
icon('omasnap','Camera',line('M28 48H43L49 38H71L77 48H92V82H28Z',5)+dot(60,64,13)+dot(60,64,7,ink)+dot(82,55,3));
icon('btop btop-logo','Pulse',line('M26 64H40L50 40 64 83 75 53 81 64H94',5.5));
icon('omarchy-agent-codex t3code vscode','Code',line('M41 46L26 61 41 76M79 46L94 61 79 76M68 36L52 86',5.5));
icon('claude-desktop omarchy-agent-claude','Sun',Array.from({length:12},(_,i)=>`<g transform="rotate(${i*30} 60 61)">${line('M60 49V'+(i%2?39:31),4.5)}</g>`).join('')+dot(60,61,6));
icon('steam','Steam',line('M26 65L47 76 73 49M52 82L80 58',5)+dot(76,49,17)+dot(76,49,11,ink)+dot(76,49,6)+dot(48,76,11)+dot(48,76,6,ink));
icon('superwhisper','Voice',fill('M49 43A11 11 0 0 1 71 43V59A11 11 0 0 1 49 59Z')+line('M39 57A21 21 0 0 0 81 57M60 78V87M49 87H71',4.5));
const {copyFileSync}=await import('node:fs');
copyFileSync('branding/emblem.svg','icons/omarchy.svg');
