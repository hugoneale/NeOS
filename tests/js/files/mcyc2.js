import { a, k } from './mcyc1.js'; export const b = () => 'b' + k + typeof a; try { k; } catch (e) { console.log('cyc2', e.name); }
