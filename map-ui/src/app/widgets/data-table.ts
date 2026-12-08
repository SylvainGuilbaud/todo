import { Component, input } from '@angular/core';
import { Grid } from '../deepsee/deepsee.models';

@Component({
  selector: 'app-data-table',
  template: `
    <table>
      <thead>
        <tr><th></th>@for (c of grid().columns; track $index) { <th>{{ c }}</th> }</tr>
      </thead>
      <tbody>
        @for (r of grid().rows; track $index) {
          <tr><th>{{ r.label }}</th>@for (v of r.formatted; track $index) { <td>{{ v }}</td> }</tr>
        }
      </tbody>
    </table>`,
  styles: `
    :host { display: block; overflow: auto; height: 100%; }
    table { border-collapse: collapse; font-size: .85rem; width: 100%; }
    th, td { padding: .2rem .5rem; border-bottom: 1px solid #e3e6ea; white-space: nowrap; }
    thead th { position: sticky; top: 0; background: #eef1f5; text-align: right; }
    tbody th { text-align: left; font-weight: 500; }
    td { text-align: right; font-variant-numeric: tabular-nums; }`,
})
export class DataTable {
  readonly grid = input.required<Grid>();
}
