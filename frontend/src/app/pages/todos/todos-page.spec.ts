import { TestBed } from '@angular/core/testing';
import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TodosPage } from './todos-page';

describe('TodosPage', () => {
  let httpMock: HttpTestingController;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [TodosPage],
      providers: [provideHttpClient(), provideHttpClientTesting()],
    }).compileComponents();
    httpMock = TestBed.inject(HttpTestingController);
  });

  afterEach(() => httpMock.verify());

  it('should load and render todos', async () => {
    const fixture = TestBed.createComponent(TodosPage);
    fixture.detectChanges();

    httpMock.expectOne('/api/todos').flush([
      { id: 1, title: 'Test todo', description: null, completed: false, createdAt: '2026-01-01T00:00:00', updatedAt: '2026-01-01T00:00:00', imageIds: [] },
    ]);
    await fixture.whenStable();

    const compiled = fixture.nativeElement as HTMLElement;
    expect(compiled.querySelector('h1')?.textContent).toContain('TODO 管理');
    expect(compiled.querySelector('td.title')?.textContent).toContain('Test todo');
  });

  it('should show thumbnails and open the viewer on click', async () => {
    const fixture = TestBed.createComponent(TodosPage);
    fixture.detectChanges();

    httpMock.expectOne('/api/todos').flush([
      { id: 7, title: '写真付き', description: null, completed: false, createdAt: '2026-01-01T00:00:00', updatedAt: '2026-01-01T00:00:00', imageIds: [11, 12] },
    ]);
    await fixture.whenStable();

    const compiled = fixture.nativeElement as HTMLElement;
    const thumbs = compiled.querySelectorAll<HTMLButtonElement>('button.thumb');
    expect(thumbs.length).toBe(2);
    expect(thumbs[0].querySelector('img')?.getAttribute('src')).toBe('/api/todos/7/images/11');
    expect(compiled.querySelector('app-image-viewer')).toBeNull();

    // 2 枚目をクリック → 2 枚目から表示
    thumbs[1].click();
    await fixture.whenStable();
    const photo = () => compiled.querySelector<HTMLImageElement>('app-image-viewer img.photo');
    expect(photo()?.getAttribute('src')).toBe('/api/todos/7/images/12');
    expect(compiled.querySelector('app-image-viewer .caption')?.textContent).toContain('2 / 2');

    // 前へ → 1 枚目
    compiled.querySelector<HTMLButtonElement>('app-image-viewer button.prev')!.click();
    await fixture.whenStable();
    expect(photo()?.getAttribute('src')).toBe('/api/todos/7/images/11');

    // 閉じる
    compiled.querySelector<HTMLButtonElement>('app-image-viewer button.close')!.click();
    await fixture.whenStable();
    expect(compiled.querySelector('app-image-viewer')).toBeNull();
  });

  it('should show a placeholder when a thumbnail fails to load', async () => {
    const fixture = TestBed.createComponent(TodosPage);
    fixture.detectChanges();

    httpMock.expectOne('/api/todos').flush([
      { id: 7, title: '写真付き', description: null, completed: false, createdAt: '2026-01-01T00:00:00', updatedAt: '2026-01-01T00:00:00', imageIds: [11] },
    ]);
    await fixture.whenStable();

    const compiled = fixture.nativeElement as HTMLElement;
    compiled.querySelector('button.thumb img')!.dispatchEvent(new Event('error'));
    await fixture.whenStable();
    expect(compiled.querySelector('button.thumb img')).toBeNull();
    expect(compiled.querySelector('button.thumb .broken')).not.toBeNull();
  });
});
