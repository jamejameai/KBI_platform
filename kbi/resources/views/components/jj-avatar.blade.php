{{--
    JJ · ជេជេ — KBI's AI, drawn as a friendly young advisor (curtain fringe, turtleneck, green KBI pin).
    Original artwork ported from docs/superpowers/specs/2026-11-23-ai-jj-preview.html. resources/js/jj/jj.js
    animates the [data-jj] parts (breathing, blinks, glances, the thinking hand and the mouth shapes).
--}}
<svg {{ $attributes->merge(['class' => 'jj-svg']) }} viewBox="0 0 360 440" aria-hidden="true" focusable="false">
    <g data-jj="body">
        <path fill="#d9ac8b" d="M164 228 L198 228 L201 284 C192 294 170 294 161 284 Z"/>
        <path fill="#1f2622" d="M48 440 C50 346 92 304 148 286 C160 292 170 296 181 296 C192 296 202 292 214 286 C270 304 312 346 314 440 Z"/>
        <path fill="#2b342e" d="M158 262 C170 268 192 268 204 262 L208 292 C196 302 166 302 154 292 Z"/>
        <path fill="none" stroke="#3a443d" stroke-width="1.6" d="M156 276 C170 282 192 282 206 276 M155 286 C170 292 192 292 207 286"/>
        <g transform="translate(246 346)"><circle r="9" fill="#2f7d4f"/><path d="M-4 4 C-4.2 1 -2.8 -2 0 -5 C2.8 -2 4.2 1 4 4 Z" fill="#dcebdd"/></g>
        <g data-jj="hand" opacity="0">
            <path fill="#1f2622" d="M214 440 L226 352 C232 338 252 336 260 348 L272 440 Z"/>
            <path fill="#ecc8aa" d="M222 356 C214 336 216 300 226 284 C232 276 244 276 248 286 C252 300 254 320 252 340 C250 354 236 362 222 356 Z"/>
            <path d="M228 286 C236 282 242 286 244 294" fill="none" stroke="#d9ac8b" stroke-width="2.5" stroke-linecap="round"/>
        </g>
    </g>
    <g data-jj="head">
        <ellipse fill="#ecc8aa" cx="125" cy="170" rx="8" ry="13"/>
        <ellipse fill="#ecc8aa" cx="237" cy="170" rx="8" ry="13"/>
        <path fill="#ecc8aa" d="M126 146 C126 98 152 74 181 74 C210 74 236 98 236 146 C236 196 214 236 181 246 C148 236 126 196 126 146 Z"/>
        <path fill="#d9ac8b" opacity=".2" d="M214 94 C232 110 238 138 234 170 C230 204 214 230 188 242 C210 224 224 194 226 160 C228 132 222 108 214 94 Z"/>
        <path fill="#211c1a" d="M123 152 C114 94 148 52 190 52 C236 54 260 94 245 152 C243 132 237 118 227 108 C214 114 201 117 189 115 C197 107 201 97 200 89 C190 103 176 111 160 113 C149 115 139 120 132 128 C127 135 125 143 123 152 Z"/>
        <path fill="#211c1a" d="M124 150 C122 160 123 168 126 174 C127 166 128 158 131 150 Z"/>
        <path fill="#211c1a" d="M244 150 C246 160 245 168 242 174 C241 166 240 158 237 150 Z"/>
        <path fill="#3a322e" opacity=".7" d="M152 68 C172 59 202 59 222 71 C202 65 174 65 152 68 Z"/>
        <g fill="none" stroke="#2a221e" stroke-linecap="round" stroke-width="3.2">
            <path data-jj="browL" d="M146 141 Q157 137 168 140"/>
            <path data-jj="browR" d="M194 140 Q205 137 216 141"/>
        </g>
        <g data-jj="eyeL"><path fill="#1d1714" d="M145 158 Q156 151 167 158 Q156 162 145 158 Z"/><circle cx="159" cy="156.5" r="1.5" fill="#fff"/></g>
        <g data-jj="eyeR"><path fill="#1d1714" d="M195 158 Q206 151 217 158 Q206 162 195 158 Z"/><circle cx="209" cy="156.5" r="1.5" fill="#fff"/></g>
        <path d="M147 164 Q156 167 165 164 M197 164 Q206 167 215 164" fill="none" stroke="#c99a7c" stroke-width="1.4" stroke-linecap="round" opacity=".6"/>
        <path d="M183 172 Q181 181 186 185" fill="none" stroke="#b98868" stroke-width="2.2" stroke-linecap="round" opacity=".55"/>
        <circle cx="150" cy="190" r="12" fill="#e9967f" opacity=".1"/>
        <circle cx="212" cy="190" r="12" fill="#e9967f" opacity=".1"/>
        {{-- Mouth shapes: only one is shown at a time; "smile" is the resting face without JavaScript or with reduced motion. --}}
        <g data-jj="mouth">
            <path data-v="rest" style="display:none" fill="none" stroke="#a4524c" stroke-width="3.2" stroke-linecap="round" d="M170 210 Q181 217 192 210"/>
            <path data-v="smile" fill="#fff" stroke="#a4524c" stroke-width="2.4" stroke-linejoin="round" d="M166 207 Q181 222 196 207 Q181 214 166 207 Z"/>
            <path data-v="M" style="display:none" fill="none" stroke="#a4524c" stroke-width="3.2" stroke-linecap="round" d="M170 211 Q181 213 192 211"/>
            <g data-v="A" style="display:none"><path fill="#7a2f2c" d="M169 207 Q181 202 193 207 Q189 223 181 224 Q173 223 169 207 Z"/><path fill="#fff" d="M172 208 Q181 205 190 208 L189 211 Q181 210 173 211 Z"/></g>
            <g data-v="E" style="display:none"><path fill="#7a2f2c" d="M165 208 Q181 203 197 208 Q191 217 181 218 Q171 217 165 208 Z"/><path fill="#fff" d="M168 209 Q181 206 194 209 L193 212 Q181 211 169 212 Z"/></g>
            <path data-v="O" style="display:none" fill="#7a2f2c" d="M175 206 Q181 200 187 206 Q190 215 181 219 Q172 215 175 206 Z"/>
        </g>
    </g>
</svg>
