import { Link } from "react-router-dom";
import { LegalPage } from "@/components/layout/LegalPage";
import { BUSINESS_IDENTITY } from "@/components/layout/business-identity";

/**
 * Terms of Service — draft template.
 *
 * Tuned for a SaaS PaaS that processes payments via a payment gateway and
 * deploys curated open-source applications to self-hosted infrastructure.
 *
 * Needs lawyer review before launch.
 */
export function TermsPage() {
  return (
    <LegalPage title="Terms of Service" lastUpdated="2026-07-21">
      <p>
        These Terms of Service (&ldquo;Terms&rdquo;) govern your use of the FluxVale platform at{" "}
        {BUSINESS_IDENTITY.websiteUrl} (the &ldquo;Service&rdquo;) operated by{" "}
        {BUSINESS_IDENTITY.legalName} (&ldquo;we,&rdquo; &ldquo;us,&rdquo; or &ldquo;our&rdquo;). By
        creating an account or using the Service, you agree to these Terms.
      </p>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">1. Eligibility</h2>
        <p>
          You must be at least 16 years old (or the age of digital consent in your jurisdiction) to
          use the Service. By using the Service, you represent that you meet this requirement and
          that you are legally able to enter into a binding agreement.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">2. Your account</h2>
        <p>
          You are responsible for maintaining the security of your account and for all activity that
          occurs under your account. Notify us immediately at{" "}
          <a
            href={`mailto:${BUSINESS_IDENTITY.contactEmail}`}
            className="text-primary hover:underline"
          >
            {BUSINESS_IDENTITY.contactEmail}
          </a>{" "}
          if you believe your account has been compromised.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">3. Acceptable use</h2>
        <p>
          You agree to comply with our{" "}
          <Link to="/acceptable-use" className="text-primary hover:underline">
            Acceptable Use Policy
          </Link>
          , which is incorporated into these Terms by reference. A summary of prohibited activities
          includes, but is not limited to:
        </p>
        <ul className="list-disc pl-6 space-y-1">
          <li>Violate any applicable law or regulation;</li>
          <li>Infringe the intellectual property or privacy rights of others;</li>
          <li>
            Distribute malware, spam, or engage in abuse, harassment, or unauthorized access to any
            system;
          </li>
          <li>Host, store, or transmit content that is illegal, harmful, or infringing;</li>
          <li>
            Attempt to disrupt, overload, or reverse-engineer the Service, or use the Service to
            attack other systems;
          </li>
          <li>Resell or sublicense access to the Service without our written consent.</li>
        </ul>
        <p className="mt-3">
          We may suspend or terminate access for violations, with or without notice, in our
          reasonable discretion. Copyright complaints are handled under our{" "}
          <Link to="/dmca" className="text-primary hover:underline">
            DMCA Policy
          </Link>
          .
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">4. Your content</h2>
        <p>
          You retain ownership of all source code, configuration files, environment variables, and
          other materials you submit to the Service (&ldquo;Content&rdquo;). You grant us a
          worldwide, non-exclusive license to host, run, copy, and display your Content solely as
          needed to operate the Service for you.
        </p>
        <p className="mt-3">
          You represent that you have the rights to submit your Content and that it does not violate
          these Terms, our{" "}
          <Link to="/acceptable-use" className="text-primary hover:underline">
            Acceptable Use Policy
          </Link>
          , or any third-party rights.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">5. Billing and credits</h2>
        <p>
          The Service uses a credit-based pay-as-you-go model. Credits are purchased through our
          payment processor and consumed by running applications. Specific rates are shown on the
          landing page and may change with notice.
        </p>
        <ul className="list-disc pl-6 space-y-1">
          <li>
            All purchases are processed by our payment processor. Card data is handled by the
            payment processor directly &mdash; we do not store it.
          </li>
          <li>
            Credits have no cash value, are non-transferable, and may expire if your account is
            closed for more than 90 days.
          </li>
          <li>
            Refunds are governed by our{" "}
            <Link to="/refund" className="text-primary hover:underline">
              Refund Policy
            </Link>
            .
          </li>
          <li>
            You are responsible for any taxes applicable to your purchases, except where we are
            legally required to collect and remit them.
          </li>
        </ul>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">6. Service availability</h2>
        <p>
          We strive to keep the Service available but do not guarantee uninterrupted operation. We
          may modify, suspend, or discontinue the Service (or any feature) at any time, with notice
          where feasible. We are not liable for downtime, data loss, or service interruptions caused
          by events outside our reasonable control.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">7. Intellectual property</h2>
        <p>
          The Service, including its software, design, and brand, is owned by{" "}
          {BUSINESS_IDENTITY.legalName} and protected by applicable intellectual-property laws.
          These Terms do not grant you any rights to our trademarks, service marks, or branding.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">8. Disclaimers</h2>
        <p>
          The Service is provided &ldquo;as is&rdquo; and &ldquo;as available,&rdquo; without
          warranties of any kind, express or implied, including merchantability, fitness for a
          particular purpose, or non-infringement. We do not warrant that the Service will be
          error-free, secure, or available at all times.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">9. Limitation of liability</h2>
        <p>
          To the maximum extent permitted by law, {BUSINESS_IDENTITY.legalName}, its operators, and
          affiliates shall not be liable for any indirect, incidental, special, consequential, or
          punitive damages, or any loss of data, revenue, or profits, arising out of your use of the
          Service. Our aggregate liability for any claim is limited to the amount you paid us in the
          12 months preceding the claim.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">10. Indemnification</h2>
        <p>
          You agree to indemnify and hold {BUSINESS_IDENTITY.legalName} harmless from claims,
          damages, and expenses arising from your Content or your violation of these Terms.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">11. Termination</h2>
        <p>
          You may delete your account at any time. We may suspend or terminate your account if you
          violate these Terms or if we reasonably believe you have done so. On termination, running
          applications will be stopped and your data will be deleted in accordance with our{" "}
          <Link to="/privacy" className="text-primary hover:underline">
            Privacy Policy
          </Link>
          .
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">12. Changes to these Terms</h2>
        <p>
          We may update these Terms from time to time. Material changes will be announced by email
          or a notice on the Service. Continued use after a change constitutes acceptance of the
          revised Terms.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">13. Governing law</h2>
        <p>
          These Terms are governed by the laws of {BUSINESS_IDENTITY.country}, without regard to its
          conflict-of-laws principles. Disputes will be resolved in the courts of{" "}
          {BUSINESS_IDENTITY.country}, subject to any mandatory consumer-protection rights in your
          jurisdiction.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">14. Contact</h2>
        <p>
          Operated by {BUSINESS_IDENTITY.operatorName}, {BUSINESS_IDENTITY.country}. Questions?{" "}
          <a
            href={`mailto:${BUSINESS_IDENTITY.contactEmail}`}
            className="text-primary hover:underline"
          >
            {BUSINESS_IDENTITY.contactEmail}
          </a>
          .
        </p>
      </section>
    </LegalPage>
  );
}
