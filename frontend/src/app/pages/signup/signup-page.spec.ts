import { TestBed } from '@angular/core/testing';
import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { provideRouter, Router } from '@angular/router';
import { SignUpPage } from './signup-page';

describe('SignUpPage', () => {
  let httpMock: HttpTestingController;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [SignUpPage],
      providers: [provideHttpClient(), provideHttpClientTesting(), provideRouter([])],
    }).compileComponents();
    httpMock = TestBed.inject(HttpTestingController);
  });

  afterEach(() => httpMock.verify());

  function type(el: HTMLElement, selector: string, value: string) {
    const input = el.querySelector<HTMLInputElement>(selector)!;
    input.value = value;
    input.dispatchEvent(new Event('input'));
    input.dispatchEvent(new Event('blur'));
  }

  async function sendCode() {
    const fixture = TestBed.createComponent(SignUpPage);
    fixture.detectChanges();
    const el = fixture.nativeElement as HTMLElement;
    type(el, 'input[formControlName=email]', ' taro@example.com ');
    el.querySelector('form')!.dispatchEvent(new Event('submit'));
    const req = httpMock.expectOne('/api/auth/register');
    expect(req.request.body).toEqual({ email: 'taro@example.com' });
    req.flush({ message: 'ok' });
    await fixture.whenStable();
    fixture.detectChanges();
    return fixture;
  }

  it('asks for the 6-digit code after sending it', async () => {
    const fixture = await sendCode();
    const el = fixture.nativeElement as HTMLElement;
    expect(el.textContent).toContain('taro@example.com');
    expect(el.querySelector('input[formControlName=code]')).not.toBeNull();
  });

  it('rejects a code that is not 6 digits without calling the API', async () => {
    const fixture = await sendCode();
    const el = fixture.nativeElement as HTMLElement;
    type(el, 'input[formControlName=code]', '12a45');
    type(el, 'input[formControlName=password]', 'password1');
    type(el, 'input[formControlName=passwordConfirm]', 'password1');
    el.querySelector('form')!.dispatchEvent(new Event('submit'));
    fixture.detectChanges();

    expect(el.textContent).toContain('確認コードは6桁の数字で入力してください');
    httpMock.expectNone('/api/auth/activate');
  });

  it('activates with the code and moves to the TODO page', async () => {
    const fixture = await sendCode();
    const router = TestBed.inject(Router);
    const navigate = vi.spyOn(router, 'navigate').mockResolvedValue(true);
    const el = fixture.nativeElement as HTMLElement;
    type(el, 'input[formControlName=code]', '012345');
    type(el, 'input[formControlName=password]', 'password1');
    type(el, 'input[formControlName=passwordConfirm]', 'password1');
    el.querySelector('form')!.dispatchEvent(new Event('submit'));

    const req = httpMock.expectOne('/api/auth/activate');
    expect(req.request.body).toEqual({
      email: 'taro@example.com',
      code: '012345',
      password: 'password1',
      passwordConfirm: 'password1',
    });
    req.flush({ id: 1, email: 'taro@example.com' });
    expect(navigate).toHaveBeenCalledWith(['/todos']);
  });

  it('shows the server error for a wrong code', async () => {
    const fixture = await sendCode();
    const el = fixture.nativeElement as HTMLElement;
    type(el, 'input[formControlName=code]', '999999');
    type(el, 'input[formControlName=password]', 'password1');
    type(el, 'input[formControlName=passwordConfirm]', 'password1');
    el.querySelector('form')!.dispatchEvent(new Event('submit'));
    httpMock
      .expectOne('/api/auth/activate')
      .flush({ errors: ['確認コードが正しくないか、有効期限が切れています。'] }, { status: 400, statusText: 'Bad Request' });
    fixture.detectChanges();
    expect(el.textContent).toContain('確認コードが正しくないか');
  });
});
