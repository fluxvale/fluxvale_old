import { LegalPage } from "@/components/layout/LegalPage";
import { BUSINESS_IDENTITY } from "@/components/layout/business-identity";

/**
 * DMCA Policy — draft template.
 *
 * Establishes the takedown notice procedure required for DMCA safe harbor
 * protection (17 U.S.C. § 512). Without a published DMCA policy, FluxVale
 * has no safe harbor against copyright claims for user-uploaded content
 * (e.g., ebooks in Kavita, media in Jellyfin).
 *
 * Needs lawyer review before launch.
 */
export function DmcaPage() {
  return (
    <LegalPage title="DMCA Policy" lastUpdated="2026-07-23">
      <p>
        {BUSINESS_IDENTITY.legalName} respects the intellectual property rights of others and
        expects users of the FluxVale platform (the &ldquo;Service&rdquo;) to do the same. This
        policy describes how copyright holders can report content they believe infringes their
        rights when hosted on applications running on the Service.
      </p>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">1. Reporting infringement</h2>
        <p>
          If you believe that content accessible through the Service infringes your copyright, you
          may submit a takedown notice to our designated copyright agent at{" "}
          <a
            href={`mailto:${BUSINESS_IDENTITY.copyrightEmail}`}
            className="text-primary hover:underline"
          >
            {BUSINESS_IDENTITY.copyrightEmail}
          </a>
          . Your notice must include the following information (per 17 U.S.C. § 512(c)(3)):
        </p>
        <ul className="list-disc pl-6 space-y-1">
          <li>
            A physical or electronic signature of the copyright owner or a person authorized to act
            on their behalf;
          </li>
          <li>
            Identification of the copyrighted work you claim has been infringed (or a representative
            list if multiple works);
          </li>
          <li>
            Identification of the specific material on the Service that you claim is infringing,
            including enough detail for us to locate it (e.g., the application name, URL, and
            description of the content);
          </li>
          <li>Your contact information, including full name, address, email, and phone number;</li>
          <li>
            A statement that you have a good-faith belief that the disputed use is not authorized by
            the copyright owner, its agent, or the law; and
          </li>
          <li>
            A statement, made under penalty of perjury, that the information in your notice is
            accurate and that you are the copyright owner or authorized to act on their behalf.
          </li>
        </ul>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">2. Our response</h2>
        <p>
          Upon receiving a valid takedown notice, we will expeditiously remove or disable access to
          the identified material and notify the account owner of the removal. We reserve the right
          to decline a notice that does not meet the requirements above.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">3. Counter-notice</h2>
        <p>
          If you believe your content was removed in error or misidentification, you may submit a
          counter-notice to{" "}
          <a
            href={`mailto:${BUSINESS_IDENTITY.copyrightEmail}`}
            className="text-primary hover:underline"
          >
            {BUSINESS_IDENTITY.copyrightEmail}
          </a>
          . The counter-notice must include:
        </p>
        <ul className="list-disc pl-6 space-y-1">
          <li>Your physical or electronic signature;</li>
          <li>Identification of the removed material and its location before removal;</li>
          <li>
            A statement under penalty of perjury that you have a good-faith belief the material was
            removed or disabled as a result of mistake or misidentification;
          </li>
          <li>
            Your name, address, phone number, and a statement that you consent to the jurisdiction
            of the federal court in your district (or if outside the US, the jurisdiction where
            {BUSINESS_IDENTITY.legalName} is located).
          </li>
        </ul>
        <p className="mt-3">
          If we do not receive notice from the original complainant that they have filed a court
          action within 10&ndash;14 business days of receiving a valid counter-notice, we may
          restore the removed material.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">4. Repeat infringers</h2>
        <p>
          We will terminate the accounts of users who are determined to be repeat infringers in our
          reasonable discretion, consistent with the DMCA. Account termination for repeat
          infringement is without refund, as stated in our{" "}
          <a href="/refund" className="text-primary hover:underline">
            Refund Policy
          </a>
          .
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">5. Contact us</h2>
        <p>
          Designated copyright agent:{" "}
          <a
            href={`mailto:${BUSINESS_IDENTITY.copyrightEmail}`}
            className="text-primary hover:underline"
          >
            {BUSINESS_IDENTITY.copyrightEmail}
          </a>
        </p>
      </section>
    </LegalPage>
  );
}
